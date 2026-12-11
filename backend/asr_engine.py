"""On-demand local speech-to-text engine with SRT/VTT subtitles and smart >18s passage trimming."""
from __future__ import annotations

import gc
import logging
import subprocess
import tempfile
import time
from pathlib import Path
from typing import Optional

import numpy as np
import soundfile as sf

from model_discovery import discover_asr_models, discover_ffmpeg

logger = logging.getLogger("zalvikstudio.asr")


def _fmt_srt_ts(seconds: float) -> str:
    ms = max(0, int(round(seconds * 1000)))
    h = ms // 3600000
    ms %= 3600000
    m = ms // 60000
    ms %= 60000
    s = ms // 1000
    ms %= 1000
    return f"{h:02d}:{m:02d}:{s:02d},{ms:03d}"


def _fmt_vtt_ts(seconds: float) -> str:
    return _fmt_srt_ts(seconds).replace(",", ".")


def build_subtitles(segments: list[dict]) -> tuple[str, str]:
    srt_lines = []
    vtt_lines = ["WEBVTT", ""]
    for idx, seg in enumerate(segments, start=1):
        st = float(seg["start"])
        en = float(seg["end"])
        txt = str(seg["text"]).strip()
        srt_lines.append(f"{idx}\n{_fmt_srt_ts(st)} --> {_fmt_srt_ts(en)}\n{txt}\n")
        vtt_lines.append(f"{_fmt_vtt_ts(st)} --> {_fmt_vtt_ts(en)}\n{txt}\n")
    return "\n".join(srt_lines).strip() + "\n", "\n".join(vtt_lines).strip() + "\n"


def load_audio_mono_16k(
    audio_path: str,
    start_s: Optional[float] = None,
    end_s: Optional[float] = None,
) -> tuple[np.ndarray, float]:
    path = Path(audio_path)
    if not path.exists():
        raise FileNotFoundError(f"Audio/video file not found: {audio_path}")

    ffmpeg = discover_ffmpeg()
    if ffmpeg:
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=True) as tmp:
            cmd = [ffmpeg, "-y", "-hide_banner", "-loglevel", "error"]
            if start_s is not None and start_s > 0:
                cmd.extend(["-ss", f"{start_s:.3f}"])
            if end_s is not None and end_s > 0:
                dur = max(0.2, end_s - (start_s or 0.0))
                cmd.extend(["-t", f"{dur:.3f}"])
            cmd.extend(["-i", str(path), "-ac", "1", "-ar", "16000", "-f", "wav", tmp.name])
            proc = subprocess.run(cmd, capture_output=True, text=True)
            if proc.returncode == 0:
                wav, sr = sf.read(tmp.name, dtype="float32")
                if wav.ndim > 1:
                    wav = wav.mean(axis=1)
                return wav, float(len(wav)) / sr

    wav, sr = sf.read(str(path), dtype="float32")
    if wav.ndim > 1:
        wav = wav.mean(axis=1)
    if start_s is not None or end_s is not None:
        s_idx = max(0, int((start_s or 0.0) * sr))
        e_idx = int(end_s * sr) if end_s is not None else len(wav)
        wav = wav[s_idx:e_idx]
    dur_s = len(wav) / float(sr)
    if sr != 16000 and len(wav) > 0:
        from mlx_audio.codec.models.higgs_audio.higgs_audio import _sinc_resample

        wav = _sinc_resample(wav, sr, 16000).astype(np.float32)
    return wav, dur_s


def _pick_best_speech_window(audio_16k: np.ndarray, window_s: float = 12.0) -> tuple[float, float]:
    sr = 16000
    total_s = len(audio_16k) / sr
    if total_s <= window_s:
        return 0.0, round(total_s, 2)
    win_samples = int(window_s * sr)
    hop_samples = int(0.5 * sr)
    best_start = 0
    best_score = -1.0
    for start in range(0, max(1, len(audio_16k) - win_samples + 1), hop_samples):
        seg = audio_16k[start : start + win_samples]
        frames = seg[: (len(seg) // 800) * 800].reshape(-1, 800)
        rms = np.sqrt(np.mean(frames**2, axis=1))
        active = float(np.sum((rms > 0.015) & (rms < 0.7)))
        if active > best_score:
            best_score = active
            best_start = start

    best_end = min(len(audio_16k), best_start + win_samples)

    def _nudge_to_pause(center: int, min_pos: int, max_pos: int) -> int:
        lo = max(min_pos, center - int(0.5 * sr))
        hi = min(max_pos, center + int(0.5 * sr))
        step = int(0.04 * sr)
        if hi - lo <= step:
            return center
        best_p = center
        best_rms = float("inf")
        for pos in range(lo, hi - step + 1, step):
            r = float(np.sqrt(np.mean(audio_16k[pos : pos + step] ** 2)))
            if r < best_rms:
                best_rms = r
                best_p = pos + step // 2
        return best_p

    nudged_start = _nudge_to_pause(best_start, 0, max(0, best_end - int(4.0 * sr)))
    nudged_end = _nudge_to_pause(best_end, min(len(audio_16k), nudged_start + int(4.0 * sr)), len(audio_16k))
    if (nudged_end - nudged_start) / sr > 15.0:
        nudged_end = nudged_start + int(14.5 * sr)
    return round(nudged_start / sr, 2), round(min(total_s, nudged_end / sr), 2)


def transcribe_reference(
    audio_path: str,
    model_id: str = "sherpa-parakeet-v3",
    language: Optional[str] = None,
    start_s: Optional[float] = None,
    end_s: Optional[float] = None,
    auto_trim_long: bool = True,
) -> dict:
    """Transcribe audio/video with optional >18s smart trimming and SRT/VTT output."""
    t0 = time.perf_counter()
    models = {m.id: m for m in discover_asr_models() if m.ready}
    if not models:
        raise RuntimeError(
            "No local speech-to-text models are installed. Download Parakeet v3, Whisper Tiny, or Faster-Whisper Large-v3 in Model Manager, or enter the transcript manually."
        )
    selected = models.get(model_id) or next(iter(models.values()))
    audio_16k, orig_dur_s = load_audio_mono_16k(audio_path, start_s=start_s, end_s=end_s)
    if len(audio_16k) < 1600:
        raise ValueError("Audio clip is too short (<0.1s) or silent.")

    clip_start = start_s or 0.0
    clip_end = end_s if end_s is not None else round(clip_start + len(audio_16k) / 16000.0, 2)
    auto_trimmed = False
    text = ""
    detected_lang = language or "en"
    out_segments: list[dict] = []

    if selected.engine == "faster-whisper":
        from faster_whisper import WhisperModel

        assert selected.snapshot_path is not None
        fw = WhisperModel(selected.snapshot_path, device="cpu", compute_type="int8", local_files_only=True)
        total_clip_s = len(audio_16k) / 16000.0
        pre_offset_s = 0.0
        work_fw_audio = audio_16k
        if auto_trim_long and total_clip_s > 30.0:
            w_s, w_e = _pick_best_speech_window(audio_16k, window_s=20.0)
            work_fw_audio = audio_16k[int(w_s * 16000) : int(w_e * 16000)]
            pre_offset_s = w_s

        try:
            with tempfile.NamedTemporaryFile(suffix=".wav", delete=True) as tmp:
                sf.write(tmp.name, work_fw_audio, 16000)
                lang_arg = None if not language or language.lower() in ("auto", "none", "hinglish", "auto-detect") else language
                segments, info = fw.transcribe(tmp.name, language=lang_arg, vad_filter=True)
                seg_list = list(segments)
                detected_lang = getattr(info, "language", detected_lang) or detected_lang

                for s in seg_list:
                    out_segments.append({
                        "start": round(pre_offset_s + float(s.start), 2),
                        "end": round(pre_offset_s + float(s.end), 2),
                        "text": s.text.strip(),
                    })

                if auto_trim_long and total_clip_s > 18.0 and seg_list:
                    best_span: Optional[tuple[float, float, str]] = None
                    best_chars = -1
                    for i in range(len(seg_list)):
                        s0 = seg_list[i].start
                        parts = []
                        e_last = seg_list[i].end
                        for j in range(i, len(seg_list)):
                            if seg_list[j].end - s0 > 14.0 and parts:
                                break
                            parts.append(seg_list[j].text.strip())
                            e_last = seg_list[j].end
                            if e_last - s0 >= 10.0:
                                break
                        joined = " ".join(p for p in parts if p).strip()
                        if len(joined) > best_chars and (e_last - s0) <= 18.0:
                            best_chars = len(joined)
                            best_span = (s0, e_last, joined)
                    if best_span and best_span[2]:
                        clip_start = round((start_s or 0.0) + pre_offset_s + max(0.0, best_span[0] - 0.1), 2)
                        clip_end = round((start_s or 0.0) + pre_offset_s + best_span[1] + 0.15, 2)
                        text = best_span[2]
                        auto_trimmed = True
                    else:
                        text = " ".join(s["text"] for s in out_segments).strip()
                else:
                    text = " ".join(s["text"] for s in out_segments).strip()
        finally:
            del fw
            gc.collect()

    elif selected.engine == "sherpa-onnx":
        import sherpa_onnx

        assert selected.snapshot_path is not None
        snap = Path(selected.snapshot_path)
        total_clip_s = len(audio_16k) / 16000.0
        work_audio = audio_16k
        if auto_trim_long and total_clip_s > 18.0:
            w_start, w_end = _pick_best_speech_window(audio_16k, window_s=12.0)
            work_audio = audio_16k[int(w_start * 16000) : int(w_end * 16000)]
            clip_start = round((start_s or 0.0) + w_start, 2)
            clip_end = round((start_s or 0.0) + w_end, 2)
            auto_trimmed = True

        if "whisper" in selected.id:
            lang_code = "en" if not language or language.lower() in ("auto", "none") else language[:2].lower()
            recognizer = sherpa_onnx.OfflineRecognizer.from_whisper(
                encoder=str(snap / "tiny-encoder.int8.onnx"),
                decoder=str(snap / "tiny-decoder.int8.onnx"),
                tokens=str(snap / "tiny-tokens.txt"),
                language=lang_code,
                task="transcribe",
                num_threads=4,
            )
            detected_lang = lang_code
        else:
            recognizer = sherpa_onnx.OfflineRecognizer.from_transducer(
                encoder=str(snap / "encoder.int8.onnx"),
                decoder=str(snap / "decoder.int8.onnx"),
                joiner=str(snap / "joiner.int8.onnx"),
                tokens=str(snap / "tokens.txt"),
                num_threads=4,
                model_type="nemo_transducer",
            )
        try:
            if not auto_trim_long and total_clip_s > 25.0:
                # Chunk long full-file transcription into ~20s windows for clean SRT segments
                win_len = 20 * 16000
                all_parts = []
                for off in range(0, len(audio_16k), win_len):
                    chunk = audio_16k[off : off + win_len]
                    if len(chunk) < 1600:
                        continue
                    stream = recognizer.create_stream()
                    stream.accept_waveform(16000, chunk)
                    recognizer.decode_stream(stream)
                    piece = stream.result.text.strip()
                    if piece:
                        all_parts.append(piece)
                        out_segments.append({
                            "start": round(off / 16000.0, 2),
                            "end": round((off + len(chunk)) / 16000.0, 2),
                            "text": piece,
                        })
                text = " ".join(all_parts).strip()
            else:
                stream = recognizer.create_stream()
                stream.accept_waveform(16000, work_audio)
                recognizer.decode_stream(stream)
                text = stream.result.text.strip()
                if text:
                    out_segments.append({"start": clip_start, "end": clip_end, "text": text})
        finally:
            del recognizer
            gc.collect()
    else:
        raise ValueError(f"Unsupported ASR engine: {selected.engine}")

    srt_text, vtt_text = build_subtitles(out_segments if out_segments else ([{"start": clip_start, "end": clip_end, "text": text}] if text else []))
    elapsed = round(time.perf_counter() - t0, 3)
    return {
        "text": text,
        "language": detected_lang,
        "model_id": selected.id,
        "model_name": selected.name,
        "elapsed_s": elapsed,
        "auto_trimmed": auto_trimmed,
        "clip_start_s": clip_start,
        "clip_end_s": clip_end,
        "original_duration_s": round(orig_dur_s, 2),
        "segments": out_segments,
        "srt": srt_text,
        "vtt": vtt_text,
    }


if __name__ == "__main__":
    import argparse
    import json

    parser = argparse.ArgumentParser()
    parser.add_argument("--audio", required=True)
    parser.add_argument("--model", default="faster-whisper-large-v3")
    parser.add_argument("--language", default=None)
    parser.add_argument("--start", type=float, default=None)
    parser.add_argument("--end", type=float, default=None)
    parser.add_argument("--auto-trim", action="store_true")
    args = parser.parse_args()

    res = transcribe_reference(
        audio_path=args.audio,
        model_id=args.model,
        language=args.language,
        start_s=args.start,
        end_s=args.end,
        auto_trim_long=args.auto_trim,
    )
    print(json.dumps(res))
