"""Audio post-processing, studio mastering FX, pitch shifting, acoustic profiling, and A/V muxing."""
from __future__ import annotations

import math
import subprocess
import tempfile
import wave
from pathlib import Path
from typing import Optional

import numpy as np

from model_discovery import discover_ffmpeg


def trim_silence_gentle(audio: np.ndarray, sr: int = 24000) -> np.ndarray:
    if len(audio) < int(0.4 * sr):
        return audio
    win = int(0.02 * sr)
    n_win = len(audio) // win
    if n_win <= 4:
        return audio
    frames = audio[: n_win * win].reshape(n_win, win)
    rms = np.sqrt(np.mean(frames**2, axis=1))
    peak_rms = float(np.max(rms))
    if peak_rms <= 1e-5:
        return audio
    thresh = max(peak_rms * 0.02, 0.004)
    active = np.where(rms > thresh)[0]
    if len(active) == 0:
        return audio
    start_samp = max(0, (int(active[0]) - 4) * win)
    end_samp = min(len(audio), (int(active[-1]) + 9) * win)
    trimmed = audio[start_samp:end_samp].copy()

    fade_n = min(int(0.012 * sr), len(trimmed) // 4)
    if fade_n > 1:
        ramp = np.linspace(0.0, 1.0, fade_n, dtype=np.float32)
        trimmed[:fade_n] *= ramp
        trimmed[-fade_n:] *= ramp[::-1]
    return trimmed


def highpass_80hz(audio: np.ndarray, sr: int = 24000) -> np.ndarray:
    """Zero-dependency 1st-order 80 Hz DC/rumble filter."""
    if len(audio) < 8:
        return audio
    rc = 1.0 / (2.0 * np.pi * 80.0)
    dt = 1.0 / float(sr)
    alpha = rc / (rc + dt)
    y = np.empty_like(audio, dtype=np.float32)
    y[0] = 0.0
    prev_x = float(audio[0])
    prev_y = 0.0
    for i in range(1, len(audio)):
        cur_x = float(audio[i])
        prev_y = alpha * (prev_y + cur_x - prev_x)
        y[i] = prev_y
        prev_x = cur_x
    return y


def normalize_broadcast(audio: np.ndarray, target_rms: float = 0.14) -> np.ndarray:
    """Broadcast-friendly RMS normalization with soft tanh peak safety."""
    if len(audio) == 0:
        return audio
    rms = float(np.sqrt(np.mean(audio**2)))
    if rms > 1e-4:
        gain = min(4.0, max(0.25, target_rms / rms))
        audio = audio * gain
    peak = float(np.max(np.abs(audio)))
    if peak > 0.92:
        audio = np.tanh(audio * 1.15) / np.tanh(1.15) * 0.94
    return audio.astype(np.float32, copy=False)


def crossfade_concat(chunks: list[np.ndarray], pauses_ms: list[int], sr: int = 24000) -> np.ndarray:
    if not chunks:
        return np.zeros((0,), dtype=np.float32)
    if len(chunks) == 1:
        return chunks[0]

    out_parts: list[np.ndarray] = [chunks[0]]
    fade_len = int(0.02 * sr)

    for idx in range(1, len(chunks)):
        pause_ms = pauses_ms[idx - 1] if idx - 1 < len(pauses_ms) else 160
        if pause_ms > 0:
            out_parts.append(np.zeros((int((pause_ms / 1000.0) * sr),), dtype=np.float32))
            out_parts.append(chunks[idx])
        else:
            prev = out_parts[-1]
            curr = chunks[idx]
            ol = min(fade_len, len(prev), len(curr))
            if ol > 4:
                w = np.linspace(0.0, 1.0, ol, dtype=np.float32)
                blended = prev[-ol:] * (1.0 - w) + curr[:ol] * w
                out_parts[-1] = prev[:-ol]
                out_parts.append(blended)
                out_parts.append(curr[ol:])
            else:
                out_parts.append(curr)

    return np.concatenate(out_parts)


def write_wav(path: str, audio: np.ndarray, sample_rate: int = 24000) -> float:
    arr = np.asarray(audio, dtype=np.float32).squeeze()
    peak = float(np.max(np.abs(arr))) if len(arr) else 0.0
    if peak > 0.96:
        arr = arr * (0.95 / peak)
    arr = np.clip(arr, -1.0, 1.0)
    pcm = (arr * 32767.0).astype(np.int16)
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        wf.writeframes(pcm.tobytes())
    return round(len(arr) / float(sample_rate), 3)


def _decode_audio_24k_mono(
    source_path: str,
    start_s: Optional[float] = None,
    end_s: Optional[float] = None,
) -> np.ndarray:
    ffmpeg = discover_ffmpeg()
    if ffmpeg:
        cmd = [ffmpeg, "-y", "-hide_banner", "-loglevel", "error"]
        if start_s is not None and start_s > 0:
            cmd.extend(["-ss", f"{start_s:.3f}"])
        if end_s is not None and end_s > 0:
            dur = max(0.2, end_s - (start_s or 0.0))
            cmd.extend(["-t", f"{dur:.3f}"])
        cmd.extend([
            "-i", source_path,
            "-ac", "1", "-ar", "24000", "-f", "f32le", "pipe:1",
        ])
        proc = subprocess.run(cmd, capture_output=True)
        if proc.returncode == 0 and proc.stdout:
            return np.frombuffer(proc.stdout, dtype=np.float32).copy()

    # Pure Python WAV fallback
    with wave.open(source_path, "rb") as wf:
        raw = wf.readframes(wf.getnframes())
        sw = wf.getsampwidth()
        ch = wf.getnchannels()
        sr = wf.getframerate() or 24000
    if sw == 2:
        arr = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
    elif sw == 4:
        arr = np.frombuffer(raw, dtype=np.int32).astype(np.float32) / 2147483648.0
    else:
        arr = np.frombuffer(raw, dtype=np.float32)
    if ch > 1:
        arr = arr.reshape(-1, ch).mean(axis=1)
    if start_s is not None or end_s is not None:
        s_idx = max(0, int((start_s or 0.0) * sr))
        e_idx = int(end_s * sr) if end_s is not None else len(arr)
        arr = arr[s_idx:e_idx]
    return arr


FX_PRESETS: dict[str, dict] = {
    "raw": {"highpass_hz": 0, "warmth_db": 0.0, "clarity_db": 0.0, "normalize": False, "radio": False},
    "studio_clean": {"highpass_hz": 80, "warmth_db": 1.0, "clarity_db": 1.5, "normalize": True, "radio": False},
    "broadcast_warm": {"highpass_hz": 75, "warmth_db": 4.0, "clarity_db": 2.0, "normalize": True, "radio": False},
    "podcast_crisp": {"highpass_hz": 100, "warmth_db": 1.5, "clarity_db": 4.0, "normalize": True, "radio": False},
    "airy_bright": {"highpass_hz": 90, "warmth_db": -0.5, "clarity_db": 5.5, "normalize": True, "radio": False},
    "vintage_radio": {"highpass_hz": 280, "warmth_db": 2.0, "clarity_db": -2.0, "normalize": True, "radio": True},
}


def apply_studio_fx(
    source_path: str,
    out_wav_path: str,
    preset: str = "studio_clean",
    highpass_hz: Optional[int] = None,
    warmth_db: Optional[float] = None,
    clarity_db: Optional[float] = None,
    pitch_semitones: float = 0.0,
    tempo: float = 1.0,
    trim_silence: bool = True,
    fade_in_ms: int = 12,
    fade_out_ms: int = 24,
    normalize: Optional[bool] = None,
) -> dict:
    """Apply studio DSP chain via ffmpeg + broadcast NumPy mastering cleanly."""
    cfg = FX_PRESETS.get(preset, FX_PRESETS["studio_clean"])
    hp = int(cfg["highpass_hz"] if highpass_hz is None else highpass_hz)
    warm = float(cfg["warmth_db"] if warmth_db is None else warmth_db)
    clarity = float(cfg["clarity_db"] if clarity_db is None else clarity_db)
    do_norm = bool(cfg["normalize"] if normalize is None else normalize)
    radio = bool(cfg.get("radio", False))

    pitch_semitones = max(-6.0, min(6.0, float(pitch_semitones)))
    tempo = max(0.65, min(1.6, float(tempo)))

    ffmpeg = discover_ffmpeg()
    sr = 24000
    work_wav = source_path

    with tempfile.TemporaryDirectory() as td:
        if ffmpeg:
            filters: list[str] = []
            if hp > 10:
                filters.append(f"highpass=f={hp}")
            if radio:
                filters.append("lowpass=f=3400")
            if abs(warm) >= 0.25:
                filters.append(f"bass=g={warm:.2f}:f=180:w=0.6")
            if abs(clarity) >= 0.25:
                filters.append(f"treble=g={clarity:.2f}:f=3800:w=0.6")
            if abs(pitch_semitones) >= 0.05:
                factor = math.pow(2.0, pitch_semitones / 12.0)
                comp_tempo = max(0.5, min(2.0, tempo / factor))
                filters.append(f"asetrate={int(round(sr * factor))},aresample={sr},atempo={comp_tempo:.4f}")
            elif abs(tempo - 1.0) >= 0.02:
                filters.append(f"atempo={tempo:.4f}")

            filtered_tmp = str(Path(td) / "filtered.wav")
            cmd = [ffmpeg, "-y", "-hide_banner", "-loglevel", "error", "-i", source_path, "-ac", "1", "-ar", str(sr)]
            if filters:
                cmd.extend(["-af", ",".join(filters)])
            cmd.append(filtered_tmp)
            proc = subprocess.run(cmd, capture_output=True, text=True)
            if proc.returncode == 0 and Path(filtered_tmp).exists():
                work_wav = filtered_tmp

        audio = _decode_audio_24k_mono(work_wav)

    if trim_silence:
        audio = trim_silence_gentle(audio, sr)
    elif hp > 10 and not ffmpeg:
        audio = highpass_80hz(audio, sr)

    if fade_in_ms > 0 and len(audio) > 0:
        n_in = min(len(audio) // 3, int((fade_in_ms / 1000.0) * sr))
        if n_in > 2:
            audio[:n_in] *= np.linspace(0.0, 1.0, n_in, dtype=np.float32)
    if fade_out_ms > 0 and len(audio) > 0:
        n_out = min(len(audio) // 3, int((fade_out_ms / 1000.0) * sr))
        if n_out > 2:
            audio[-n_out:] *= np.linspace(1.0, 0.0, n_out, dtype=np.float32)

    if do_norm:
        audio = normalize_broadcast(audio)

    dur = write_wav(out_wav_path, audio, sr)
    rms_db = round(20.0 * math.log10(max(1e-6, float(np.sqrt(np.mean(audio**2))))), 1) if len(audio) else -60.0
    peak_db = round(20.0 * math.log10(max(1e-6, float(np.max(np.abs(audio))))), 1) if len(audio) else -60.0
    return {
        "wav_path": out_wav_path,
        "duration_s": dur,
        "rms_db": rms_db,
        "peak_db": peak_db,
        "preset": preset,
    }


def inspect_audio_qc(wav_path: str) -> dict:
    """Inspect rendered WAV fidelity: RMS dB, peak dB, clipping check, and silence ratio."""
    arr = _decode_audio_24k_mono(wav_path)
    if len(arr) == 0:
        return {
            "rms_db": -60.0,
            "peak_db": -60.0,
            "clipping_detected": False,
            "silence_ratio": 1.0,
            "qc_grade": "Empty Output",
        }
    rms = float(np.sqrt(np.mean(arr**2)))
    peak = float(np.max(np.abs(arr)))
    rms_db = round(20.0 * math.log10(max(1e-6, rms)), 1)
    peak_db = round(20.0 * math.log10(max(1e-6, peak)), 1)
    clipping = peak >= 0.992
    silence_ratio = round(float(np.mean(np.abs(arr) < 0.005)), 2)

    if clipping:
        grade = "Clipping Risk"
    elif rms_db < -30.0:
        grade = "Low Volume"
    else:
        grade = "Broadcast Pass"

    return {
        "rms_db": rms_db,
        "peak_db": peak_db,
        "clipping_detected": clipping,
        "silence_ratio": silence_ratio,
        "qc_grade": grade,
    }


def analyze_audio_characteristics(
    audio_path: str,
    start_s: Optional[float] = None,
    end_s: Optional[float] = None,
) -> dict:
    """Measure RMS, peak, pause ratio, and autocorrelation pitch F0 for Voice Profiler."""
    sr = 24000
    audio = _decode_audio_24k_mono(audio_path, start_s=start_s, end_s=end_s)
    if len(audio) == 0:
        raise ValueError("Audio file contains no decodable samples.")

    duration_s = round(len(audio) / float(sr), 2)
    rms = float(np.sqrt(np.mean(audio**2)))
    peak = float(np.max(np.abs(audio)))
    rms_db = round(20.0 * math.log10(max(1e-6, rms)), 1)
    peak_db = round(20.0 * math.log10(max(1e-6, peak)), 1)

    # Frame energy & active speech ratio
    win = int(0.03 * sr)
    n_win = max(1, len(audio) // win)
    frames = audio[: n_win * win].reshape(n_win, win)
    frame_rms = np.sqrt(np.mean(frames**2, axis=1))
    speech_thresh = max(0.008, float(np.max(frame_rms)) * 0.08)
    speech_ratio = round(float(np.mean(frame_rms > speech_thresh)), 2)

    # Autocorrelation F0 estimate over voiced frames (65 Hz - 340 Hz)
    min_lag = int(sr / 340)
    max_lag = int(sr / 65)
    f0_estimates: list[float] = []
    for i in range(n_win):
        if frame_rms[i] < speech_thresh:
            continue
        seg = frames[i] - float(np.mean(frames[i]))
        if np.sum(seg**2) < 1e-6:
            continue
        ac = np.correlate(seg, seg, mode="full")[len(seg) - 1 :]
        if ac[0] <= 0 or len(ac) <= max_lag:
            continue
        ac = ac / ac[0]
        sub = ac[min_lag:max_lag]
        best_idx = int(np.argmax(sub))
        if sub[best_idx] > 0.35:
            lag = min_lag + best_idx
            f0_estimates.append(float(sr) / float(lag))

    f0_hz = round(float(np.median(f0_estimates)), 1) if f0_estimates else 145.0
    if f0_hz < 105:
        pitch_label = "very low pitch"
        gender_hint = "male"
    elif f0_hz < 145:
        pitch_label = "low pitch"
        gender_hint = "male"
    elif f0_hz < 195:
        pitch_label = "moderate pitch"
        gender_hint = "female"
    else:
        pitch_label = "high pitch"
        gender_hint = "female"

    # High-frequency energy ratio -> timbre descriptor
    diff_rms = float(np.sqrt(np.mean(np.diff(audio) ** 2)))
    brightness = diff_rms / max(1e-5, rms)
    tone_desc = "bright & articulate" if brightness > 0.55 else ("warm & resonant" if brightness < 0.32 else "balanced studio")

    suggested_instruct = f"{gender_hint}, {pitch_label}"
    return {
        "duration_s": duration_s,
        "sample_rate": sr,
        "rms_db": rms_db,
        "peak_db": peak_db,
        "speech_activity": speech_ratio,
        "estimated_f0_hz": f0_hz,
        "pitch_label": pitch_label,
        "gender_hint": gender_hint,
        "tone_descriptor": tone_desc,
        "suggested_instruct": suggested_instruct,
    }


def concat_audio_files(
    wav_paths: list[str],
    out_wav_path: str,
    pause_ms: int = 450,
    master_audio: bool = True,
) -> dict:
    """Stitch rendered chapter / batch WAVs into one cohesive audiobook or podcast master."""
    if not wav_paths:
        raise ValueError("No chapter/audio files supplied to stitch.")
    sr = 24000
    arrays = []
    for p in wav_paths:
        arr = _decode_audio_24k_mono(p)
        if len(arr) > 0:
            arrays.append(trim_silence_gentle(arr, sr) if master_audio else arr)
    if not arrays:
        raise ValueError("All input files were empty.")
    pauses = [max(0, int(pause_ms)) for _ in range(max(0, len(arrays) - 1))]
    combined = crossfade_concat(arrays, pauses, sr)
    if master_audio:
        combined = normalize_broadcast(highpass_80hz(combined, sr))
    dur = write_wav(out_wav_path, combined, sr)
    return {"wav_path": out_wav_path, "duration_s": dur, "segments": len(arrays)}


def export_audio_file(wav_path: str, out_path: str, fmt: str = "mp3", bitrate: str = "192k") -> str:
    ffmpeg = discover_ffmpeg()
    if not ffmpeg:
        raise RuntimeError("ffmpeg is required for compressed audio export.")
    Path(out_path).parent.mkdir(parents=True, exist_ok=True)
    fmt_low = fmt.lower()
    if fmt_low == "mp3":
        codec_args = ["-c:a", "libmp3lame", "-b:a", bitrate]
    elif fmt_low in ("m4a", "aac"):
        codec_args = ["-c:a", "aac", "-b:a", bitrate]
    elif fmt_low == "flac":
        codec_args = ["-c:a", "flac"]
    elif fmt_low == "wav":
        codec_args = ["-c:a", "pcm_s16le"]
    else:
        raise ValueError(f"Unsupported export format: {fmt}")

    proc = subprocess.run(
        [ffmpeg, "-y", "-hide_banner", "-loglevel", "error", "-i", wav_path, *codec_args, out_path],
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"ffmpeg export failed: {proc.stderr.strip()}")
    return out_path


def mux_dubbed_audio_to_video(
    video_path: str,
    audio_path: str,
    out_video_path: str,
    keep_bg_mix: bool = False,
    bg_volume: float = 0.18,
) -> str:
    """Replace or softly blend background audio in MP4/MOV/MKV with dubbed voice-over."""
    ffmpeg = discover_ffmpeg()
    if not ffmpeg:
        raise RuntimeError("ffmpeg is required to mux dubbed audio into video.")
    Path(out_video_path).parent.mkdir(parents=True, exist_ok=True)

    if keep_bg_mix:
        bg_vol = max(0.02, min(0.8, float(bg_volume)))
        filter_complex = (
            f"[0:a]volume={bg_vol:.2f}[bg];"
            "[1:a]volume=1.0[fg];"
            "[bg][fg]amix=inputs=2:duration=shortest:dropout_transition=2[aout]"
        )
        cmd = [
            ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
            "-i", video_path, "-i", audio_path,
            "-filter_complex", filter_complex,
            "-c:v", "copy", "-map", "0:v:0", "-map", "[aout]",
            "-shortest", out_video_path,
        ]
        proc = subprocess.run(cmd, capture_output=True, text=True)
        if proc.returncode == 0:
            return out_video_path
        # Fall back cleanly if source video had no original audio stream

    proc = subprocess.run(
        [
            ffmpeg, "-y", "-hide_banner", "-loglevel", "error",
            "-i", video_path, "-i", audio_path,
            "-c:v", "copy", "-map", "0:v:0", "-map", "1:a:0",
            "-shortest", out_video_path,
        ],
        capture_output=True,
        text=True,
    )
    if proc.returncode != 0:
        raise RuntimeError(f"ffmpeg video mux failed: {proc.stderr.strip()}")
    return out_video_path


def remove_background_noise(
    source_path: str,
    out_wav_path: str,
    noise_floor_db: float = -26.0,
    highpass_hz: int = 85,
) -> dict:
    """Clean real-time speech denoising using FFmpeg FFT denoiser (afftdn) + rumble HPF + broadcast level."""
    ffmpeg = discover_ffmpeg()
    sr = 24000
    nf = max(-50.0, min(-12.0, float(noise_floor_db)))
    hp = max(0, min(200, int(highpass_hz)))

    with tempfile.TemporaryDirectory() as td:
        work = source_path
        if ffmpeg:
            filters = []
            if hp > 10:
                filters.append(f"highpass=f={hp}")
            filters.append(f"afftdn=nf={nf:.1f}:tn=1")
            tmp_out = str(Path(td) / "denoised.wav")
            proc = subprocess.run(
                [ffmpeg, "-y", "-hide_banner", "-loglevel", "error", "-i", source_path, "-ac", "1", "-ar", str(sr), "-af", ",".join(filters), tmp_out],
                capture_output=True,
                text=True,
            )
            if proc.returncode == 0 and Path(tmp_out).exists():
                work = tmp_out
        audio = _decode_audio_24k_mono(work)

    audio = normalize_broadcast(audio)
    dur = write_wav(out_wav_path, audio, sr)
    return {
        "wav_path": out_wav_path,
        "duration_s": dur,
        "qc": inspect_audio_qc(out_wav_path),
    }


def separate_vocals_and_accompaniment(
    source_path: str,
    vocal_out_wav: str,
    music_out_wav: str,
) -> dict:
    """Separate vocal foreground and background stems via SciPy STFT median harmonic-percussive + center masking."""
    from scipy.ndimage import median_filter
    from scipy.signal import istft, stft

    ffmpeg = discover_ffmpeg()
    sr = 24000
    stereo_mid: Optional[np.ndarray] = None
    stereo_side: Optional[np.ndarray] = None

    if ffmpeg:
        proc = subprocess.run(
            [ffmpeg, "-y", "-hide_banner", "-loglevel", "error", "-i", source_path, "-ac", "2", "-ar", str(sr), "-f", "f32le", "pipe:1"],
            capture_output=True,
        )
        if proc.returncode == 0 and proc.stdout:
            st = np.frombuffer(proc.stdout, dtype=np.float32).reshape(-1, 2)
            diff = float(np.mean(np.abs(st[:, 0] - st[:, 1])))
            if diff > 1e-3:
                stereo_mid = (st[:, 0] + st[:, 1]) * 0.5
                stereo_side = (st[:, 0] - st[:, 1]) * 0.5

    mono = stereo_mid if stereo_mid is not None else _decode_audio_24k_mono(source_path)
    if len(mono) < 512:
        raise ValueError("Audio clip too short to separate stems.")

    _, _, Z = stft(mono, fs=sr, nperseg=1024, noverlap=768)
    mag = np.abs(Z)
    # Time-median isolates steady accompaniment; frequency-median highlights percussive/speech transients
    bg_est = median_filter(mag, size=(1, 17))
    fg_est = median_filter(mag, size=(13, 1))
    eps = 1e-8
    vocal_mask = (fg_est ** 2) / (fg_est ** 2 + bg_est ** 2 + eps)

    # Vocal passband emphasis (100 Hz - 7500 Hz)
    freqs = np.linspace(0, sr / 2.0, mag.shape[0])
    band = np.clip((freqs - 75.0) / 80.0, 0.0, 1.0) * np.clip((9000.0 - freqs) / 1500.0, 0.15, 1.0)
    vocal_mask = vocal_mask * band[:, None]

    _, vocals = istft(Z * vocal_mask, fs=sr, nperseg=1024, noverlap=768)
    _, music = istft(Z * (1.0 - vocal_mask), fs=sr, nperseg=1024, noverlap=768)

    if stereo_side is not None:
        n = min(len(music), len(stereo_side))
        music[:n] = music[:n] * 0.65 + stereo_side[:n] * 0.7

    vocals = normalize_broadcast(highpass_80hz(vocals[: len(mono)].astype(np.float32), sr))
    music = normalize_broadcast(music[: len(mono)].astype(np.float32), target_rms=0.11)

    v_dur = write_wav(vocal_out_wav, vocals, sr)
    m_dur = write_wav(music_out_wav, music, sr)
    return {
        "vocal_wav_path": vocal_out_wav,
        "music_wav_path": music_out_wav,
        "vocal_duration_s": v_dur,
        "music_duration_s": m_dur,
    }


def edit_audio_clip(
    source_path: str,
    out_wav_path: str,
    trim_start_s: Optional[float] = None,
    trim_end_s: Optional[float] = None,
    gain_db: float = 0.0,
    fade_in_ms: int = 0,
    fade_out_ms: int = 0,
    speed: float = 1.0,
    reverse: bool = False,
) -> dict:
    """Slice, gain-adjust, fade, reverse, or re-time an audio clip cleanly."""
    sr = 24000
    audio = _decode_audio_24k_mono(source_path)
    if len(audio) == 0:
        raise ValueError("Source audio contains zero samples.")
    start_idx = max(0, int((trim_start_s or 0.0) * sr))
    end_idx = min(len(audio), int((trim_end_s if trim_end_s is not None else len(audio) / float(sr)) * sr))
    if end_idx <= start_idx:
        raise ValueError("Trim end time must be greater than start time.")
    audio = audio[start_idx:end_idx].copy()

    if reverse:
        audio = audio[::-1].copy()

    if abs(speed - 1.0) >= 0.02 and (ffmpeg := discover_ffmpeg()):
        with tempfile.TemporaryDirectory() as td:
            in_tmp = str(Path(td) / "in.wav")
            out_tmp = str(Path(td) / "spd.wav")
            write_wav(in_tmp, audio, sr)
            spd = max(0.5, min(2.0, float(speed)))
            proc = subprocess.run(
                [ffmpeg, "-y", "-hide_banner", "-loglevel", "error", "-i", in_tmp, "-af", f"atempo={spd:.4f}", out_tmp],
                capture_output=True,
                text=True,
            )
            if proc.returncode == 0 and Path(out_tmp).exists():
                audio = _decode_audio_24k_mono(out_tmp)

    if abs(gain_db) >= 0.1:
        audio = audio * math.pow(10.0, max(-24.0, min(24.0, float(gain_db))) / 20.0)

    if fade_in_ms > 0 and len(audio) > 0:
        n_in = min(len(audio) // 2, int((fade_in_ms / 1000.0) * sr))
        if n_in > 2:
            audio[:n_in] *= np.linspace(0.0, 1.0, n_in, dtype=np.float32)
    if fade_out_ms > 0 and len(audio) > 0:
        n_out = min(len(audio) // 2, int((fade_out_ms / 1000.0) * sr))
        if n_out > 2:
            audio[-n_out:] *= np.linspace(1.0, 0.0, n_out, dtype=np.float32)

    dur = write_wav(out_wav_path, audio, sr)
    return {"wav_path": out_wav_path, "duration_s": dur, "qc": inspect_audio_qc(out_wav_path)}


def mix_timeline_tracks(clips: list[dict], out_wav_path: str, master_audio: bool = True) -> dict:
    """Composite multiple timed audio clips onto a unified 24 kHz master timeline."""
    if not clips:
        raise ValueError("Timeline has zero clips to mix.")
    sr = 24000
    decoded: list[tuple[int, float, np.ndarray]] = []
    max_samples = 0
    for c in clips:
        clip_path = c.get("wav_path") or c.get("path")
        if not clip_path:
            continue
        arr = _decode_audio_24k_mono(str(clip_path))
        if len(arr) == 0:
            continue
        start_samp = max(0, int(float(c.get("start_s", 0.0)) * sr))
        gain = math.pow(10.0, max(-24.0, min(18.0, float(c.get("gain_db", 0.0)))) / 20.0)
        decoded.append((start_samp, gain, arr))
        max_samples = max(max_samples, start_samp + len(arr))

    if max_samples == 0 or not decoded:
        raise ValueError("No valid audio clips found on timeline.")

    canvas = np.zeros((max_samples,), dtype=np.float32)
    for start_samp, gain, arr in decoded:
        end_samp = start_samp + len(arr)
        canvas[start_samp:end_samp] += arr * gain

    if master_audio:
        canvas = normalize_broadcast(highpass_80hz(canvas, sr))
    else:
        peak = float(np.max(np.abs(canvas)))
        if peak > 0.96:
            canvas = canvas * (0.95 / peak)

    dur = write_wav(out_wav_path, canvas, sr)
    return {
        "wav_path": out_wav_path,
        "duration_s": dur,
        "clip_count": len(decoded),
        "qc": inspect_audio_qc(out_wav_path),
    }


def score_reference_quality(
    audio_path: str,
    start_s: Optional[float] = None,
    end_s: Optional[float] = None,
) -> dict:
    """Compute objective quality score (0-100) and actionable feedback for a cloning reference clip."""
    sr = 24000
    arr = _decode_audio_24k_mono(audio_path, start_s=start_s, end_s=end_s)
    if len(arr) < sr // 4:
        return {
            "quality_score": 0,
            "duration_s": round(len(arr) / float(sr), 2),
            "estimated_snr_db": 0.0,
            "clipping_ratio": 0.0,
            "speech_ratio": 0.0,
            "grade": "Too Short",
            "recommendation": "Record at least 3-15 seconds of clear speech.",
        }

    dur = round(len(arr) / float(sr), 2)
    win = int(0.03 * sr)
    n_win = max(1, len(arr) // win)
    frames = arr[: n_win * win].reshape(n_win, win)
    frame_rms = np.sqrt(np.mean(frames**2, axis=1))
    noise_floor = max(1e-6, float(np.percentile(frame_rms, 15)))
    speech_level = max(1e-6, float(np.percentile(frame_rms, 85)))
    snr_db = round(max(0.0, min(60.0, 20.0 * math.log10(speech_level / noise_floor))), 1)

    clip_ratio = round(float(np.mean(np.abs(arr) >= 0.985)), 4)
    speech_thresh = max(0.008, float(np.max(frame_rms)) * 0.08)
    speech_ratio = round(float(np.mean(frame_rms > speech_thresh)), 2)

    score = 50
    if 3.0 <= dur <= 20.0:
        score += 20
    elif dur >= 2.0:
        score += 10
    score += int(min(20, max(0, (snr_db - 10.0) * 1.0)))
    score += 10 if speech_ratio >= 0.45 else int(speech_ratio * 15)
    if clip_ratio > 0.01:
        score -= 25
    elif clip_ratio > 0.001:
        score -= 10
    score = max(0, min(100, score))

    if clip_ratio > 0.01:
        grade = "Clipping Detected"
        rec = "Lower microphone gain and re-record or run Clip Editor gain -6 dB."
    elif snr_db < 14.0:
        grade = "Noisy Background"
        rec = "Run Audio & Video -> Noise Removal before encoding your voice profile."
    elif dur < 3.0:
        grade = "Short Reference"
        rec = "A 5-15 second recording yields stronger speaker fidelity."
    elif score >= 80:
        grade = "Studio Reference"
        rec = "Clean signal with low noise floor; ready for cloning."
    else:
        grade = "Usable"
        rec = "Acceptable reference; ensure clean phrasing and moderate mic distance."

    return {
        "quality_score": score,
        "duration_s": dur,
        "estimated_snr_db": snr_db,
        "clipping_ratio": clip_ratio,
        "speech_ratio": speech_ratio,
        "grade": grade,
        "recommendation": rec,
    }
