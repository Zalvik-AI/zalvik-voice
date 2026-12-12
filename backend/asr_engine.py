"""On-demand local speech-to-text engine with SRT/VTT subtitles and smart >18s passage trimming."""
from __future__ import annotations

import gc
import logging
import os
import subprocess
import tempfile
import time
import warnings
from pathlib import Path
from typing import Optional

import numpy as np
import soundfile as sf

from model_discovery import DiscoveredModel, discover_asr_models, discover_ffmpeg

logger = logging.getLogger("zalvikstudio.asr")

# Parakeet TDT 0.6B v3 only covers 25 European languages (no Hindi/Hinglish/CJK/Arabic).
_PARAKEET_SUPPORTED_LANGS = {
    "", "auto", "auto-detect", "none",
    "en", "english", "de", "german", "es", "spanish", "fr", "french",
    "it", "italian", "pt", "portuguese", "ru", "russian", "nl", "dutch",
    "pl", "polish", "uk", "ukrainian", "bg", "bulgarian", "cs", "czech",
    "da", "danish", "el", "greek", "et", "estonian", "fi", "finnish",
    "hr", "croatian", "hu", "hungarian", "lt", "lithuanian", "lv", "latvian",
    "mt", "maltese", "ro", "romanian", "sk", "slovak", "sl", "slovenian",
    "sv", "swedish",
}

_LANG_NAME_TO_ISO = {
    "english": "en",
    "hindi": "hi",
    "spanish": "es",
    "french": "fr",
    "german": "de",
    "japanese": "ja",
    "chinese": "zh",
    "korean": "ko",
    "portuguese": "pt",
    "italian": "it",
    "arabic": "ar",
    "russian": "ru",
    "urdu": "ur",
    "bengali": "bn",
    "tamil": "ta",
    "telugu": "te",
    "marathi": "mr",
    "gujarati": "gu",
    "punjabi": "pa",
}


def _normalize_whisper_lang(language: Optional[str]) -> Optional[str]:
    clean = (language or "").strip().lower()
    if clean in ("", "auto", "auto-detect", "none", "hinglish", "hi-en", "en-hi"):
        return None
    if clean in _LANG_NAME_TO_ISO:
        return _LANG_NAME_TO_ISO[clean]
    if len(clean) == 2 and clean.isalpha():
        return clean
    return clean


def is_parakeet_compatible_language(language: Optional[str]) -> bool:
    return (language or "").strip().lower() in _PARAKEET_SUPPORTED_LANGS


def resolve_asr_candidates(
    requested_model_id: str,
    language: Optional[str] = None,
    models: Optional[dict[str, DiscoveredModel]] = None,
) -> list[DiscoveredModel]:
    """Return ordered ready ASR models for the requested model & language (non-European languages avoid Parakeet first)."""
    avail = models if models is not None else {m.id: m for m in discover_asr_models() if m.ready}
    if not avail:
        raise RuntimeError(
            "No local speech-to-text models are installed. Download Parakeet v3, Whisper Tiny, or Faster-Whisper Large-v3 in Model Manager, or enter the transcript manually."
        )

    if is_parakeet_compatible_language(language):
        order = [requested_model_id, "faster-whisper-large-v3", "sherpa-parakeet-v3", "sherpa-whisper-tiny"]
    else:
        # Non-European languages (Hindi, Hinglish, CJK, Arabic, etc.) route to Whisper first.
        order = [
            "faster-whisper-large-v3",
            requested_model_id if requested_model_id != "sherpa-parakeet-v3" else "sherpa-whisper-tiny",
            "sherpa-whisper-tiny",
            "sherpa-parakeet-v3",
        ]

    ordered: list[DiscoveredModel] = []
    seen: set[str] = set()
    for mid in order:
        if mid in avail and mid not in seen:
            ordered.append(avail[mid])
            seen.add(mid)
    for mid, mod in avail.items():
        if mid not in seen:
            ordered.append(mod)
            seen.add(mid)
    return ordered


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


def _transcribe_faster_whisper(
    selected: DiscoveredModel,
    audio_16k: np.ndarray,
    language: Optional[str],
    start_s: Optional[float],
    end_s: Optional[float],
    auto_trim_long: bool,
) -> tuple[str, str, bool, float, float, list[dict]]:
    from faster_whisper import WhisperModel

    assert selected.snapshot_path is not None
    threads = min(4, max(2, os.cpu_count() or 4))
    fw = WhisperModel(
        selected.snapshot_path,
        device="cpu",
        compute_type="int8",
        cpu_threads=threads,
        local_files_only=True,
    )
    total_clip_s = len(audio_16k) / 16000.0
    base_start = start_s or 0.0
    clip_start = base_start
    clip_end = end_s if end_s is not None else round(base_start + total_clip_s, 2)
    pre_offset_s = 0.0
    work_fw_audio = audio_16k

    if auto_trim_long and total_clip_s > 30.0:
        w_s, w_e = _pick_best_speech_window(audio_16k, window_s=20.0)
        work_fw_audio = audio_16k[int(w_s * 16000) : int(w_e * 16000)]
        pre_offset_s = w_s

    lang_arg = _normalize_whisper_lang(language)
    is_hinglish = (language or "").strip().lower() in ("hinglish", "hi-en", "en-hi")
    prompt_hint = "Namaste, let's explain this step by step in Hindi and English." if is_hinglish else None
    detected_lang = lang_arg or "en"
    out_segments: list[dict] = []
    auto_trimmed = False
    text = ""

    try:
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=True) as tmp:
            sf.write(tmp.name, work_fw_audio, 16000)
            with warnings.catch_warnings():
                warnings.simplefilter("ignore", RuntimeWarning)
                segments, info = fw.transcribe(
                    tmp.name,
                    language=lang_arg,
                    initial_prompt=prompt_hint,
                    beam_size=2,
                    condition_on_previous_text=False,
                    vad_filter=True,
                    vad_parameters={"min_silence_duration_ms": 350},
                )
                seg_list = list(segments)
            detected_lang = getattr(info, "language", detected_lang) or detected_lang

            for s in seg_list:
                piece = s.text.strip()
                if not piece:
                    continue
                out_segments.append({
                    "start": round(base_start + pre_offset_s + float(s.start), 2),
                    "end": round(base_start + pre_offset_s + float(s.end), 2),
                    "text": piece,
                })

            if auto_trim_long and total_clip_s > 18.0 and out_segments:
                best_span: Optional[tuple[float, float, str]] = None
                best_chars = -1
                for i in range(len(seg_list)):
                    s0 = float(seg_list[i].start)
                    parts = []
                    e_last = float(seg_list[i].end)
                    for j in range(i, len(seg_list)):
                        if float(seg_list[j].end) - s0 > 14.0 and parts:
                            break
                        txt_j = seg_list[j].text.strip()
                        if txt_j:
                            parts.append(txt_j)
                        e_last = float(seg_list[j].end)
                        if e_last - s0 >= 10.0:
                            break
                    joined = " ".join(parts).strip()
                    if joined and len(joined) > best_chars and (e_last - s0) <= 18.0:
                        best_chars = len(joined)
                        best_span = (s0, e_last, joined)
                if best_span and best_span[2]:
                    clip_start = round(base_start + pre_offset_s + max(0.0, best_span[0] - 0.1), 2)
                    clip_end = round(
                        min(base_start + total_clip_s, base_start + pre_offset_s + best_span[1] + 0.15),
                        2,
                    )
                    text = best_span[2]
                    auto_trimmed = True
                else:
                    text = " ".join(s["text"] for s in out_segments).strip()
            else:
                text = " ".join(s["text"] for s in out_segments).strip()
    finally:
        del fw
        gc.collect()

    return text, detected_lang, auto_trimmed, clip_start, clip_end, out_segments


def _transcribe_sherpa(
    selected: DiscoveredModel,
    audio_16k: np.ndarray,
    language: Optional[str],
    start_s: Optional[float],
    end_s: Optional[float],
    auto_trim_long: bool,
) -> tuple[str, str, bool, float, float, list[dict]]:
    import sherpa_onnx

    assert selected.snapshot_path is not None
    snap = Path(selected.snapshot_path)
    total_clip_s = len(audio_16k) / 16000.0
    base_start = start_s or 0.0
    clip_start = base_start
    clip_end = end_s if end_s is not None else round(base_start + total_clip_s, 2)
    auto_trimmed = False
    work_audio = audio_16k
    if auto_trim_long and total_clip_s > 18.0:
        w_start, w_end = _pick_best_speech_window(audio_16k, window_s=12.0)
        work_audio = audio_16k[int(w_start * 16000) : int(w_end * 16000)]
        clip_start = round(base_start + w_start, 2)
        clip_end = round(base_start + w_end, 2)
        auto_trimmed = True

    detected_lang = _normalize_whisper_lang(language) or "en"
    if "whisper" in selected.id:
        lang_code = _normalize_whisper_lang(language) or "en"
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

    out_segments: list[dict] = []
    text = ""
    try:
        if not auto_trim_long and total_clip_s > 25.0:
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
                        "start": round(base_start + off / 16000.0, 2),
                        "end": round(base_start + (off + len(chunk)) / 16000.0, 2),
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

    if not text:
        auto_trimmed = False
    return text, detected_lang, auto_trimmed, clip_start, clip_end, out_segments


def transcribe_reference(
    audio_path: str,
    model_id: str = "sherpa-parakeet-v3",
    language: Optional[str] = None,
    start_s: Optional[float] = None,
    end_s: Optional[float] = None,
    auto_trim_long: bool = True,
    allow_fallback: bool = True,
) -> dict:
    """Transcribe audio/video with language routing, empty-output fallback, >18s trimming, and SRT/VTT."""
    t0 = time.perf_counter()
    models = {m.id: m for m in discover_asr_models() if m.ready}
    candidates = resolve_asr_candidates(model_id, language=language, models=models)
    if not allow_fallback:
        candidates = [models[model_id]] if model_id in models else [candidates[0]]

    audio_16k, orig_dur_s = load_audio_mono_16k(audio_path, start_s=start_s, end_s=end_s)
    if len(audio_16k) < 1600:
        raise ValueError("Audio clip is too short (<0.1s) or silent.")

    # Gently boost quiet but non-silent clips for ASR legibility
    asr_audio = audio_16k
    peak = float(np.max(np.abs(asr_audio)))
    if 0.0005 < peak < 0.2:
        asr_audio = np.clip(asr_audio * (0.45 / peak), -1.0, 1.0).astype(np.float32)

    base_start = start_s or 0.0
    default_end = end_s if end_s is not None else round(base_start + len(audio_16k) / 16000.0, 2)
    selected = candidates[0]
    text = ""
    detected_lang = _normalize_whisper_lang(language) or "en"
    auto_trimmed = False
    clip_start = base_start
    clip_end = default_end
    out_segments: list[dict] = []

    for idx, cand in enumerate(candidates):
        selected = cand
        if cand.engine == "faster-whisper":
            text, detected_lang, auto_trimmed, clip_start, clip_end, out_segments = _transcribe_faster_whisper(
                cand, asr_audio, language, start_s, end_s, auto_trim_long
            )
        elif cand.engine == "sherpa-onnx":
            text, detected_lang, auto_trimmed, clip_start, clip_end, out_segments = _transcribe_sherpa(
                cand, asr_audio, language, start_s, end_s, auto_trim_long
            )
        else:
            raise ValueError(f"Unsupported ASR engine: {cand.engine}")

        if text.strip():
            break
        if idx + 1 < len(candidates):
            logger.warning(
                "ASR model %s returned empty speech (lang=%s); falling back to %s",
                cand.id,
                language,
                candidates[idx + 1].id,
            )

    if not text.strip():
        auto_trimmed = False
        clip_start = base_start
        clip_end = default_end

    srt_text, vtt_text = build_subtitles(
        out_segments if out_segments else ([{"start": clip_start, "end": clip_end, "text": text}] if text else [])
    )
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
    parser.add_argument("--no-fallback", action="store_true")
    args = parser.parse_args()

    res = transcribe_reference(
        audio_path=args.audio,
        model_id=args.model,
        language=args.language,
        start_s=args.start,
        end_s=args.end,
        auto_trim_long=args.auto_trim,
        allow_fallback=not args.no_fallback,
    )
    print(json.dumps(res))
