#!/usr/bin/env python3
"""Reproducible Apple Silicon M5 16 GB benchmark suite for Zalvik Voice."""
from __future__ import annotations

import json
import os
import resource
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BACKEND_DIR = ROOT / "backend"
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from asr_engine import transcribe_reference
from audio_fx import remove_background_noise, separate_vocals_and_accompaniment
from model_discovery import detect_compute_devices, discover_all
from tts_kitten import KittenTTSEngine
from tts_mlx import OmniVoiceMLXEngine


def _rss_mb() -> float:
    try:
        out = subprocess.check_output(["ps", "-o", "rss=", "-p", str(os.getpid())], text=True).strip()
        return round(int(out) / 1024.0, 1)
    except Exception:
        return round(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss / (1024 * 1024), 1)


def _peak_rss_mb() -> float:
    return round(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss / (1024 * 1024), 1)


def _chip_brand() -> str:
    try:
        return subprocess.check_output(["sysctl", "-n", "machdep.cpu.brand_string"], text=True).strip()
    except Exception:
        return "Unknown"


def main() -> int:
    results: dict = {
        "hardware": detect_compute_devices(),
        "chip_brand": _chip_brand(),
        "discovery": discover_all(),
        "benchmarks": {},
    }

    sample_text = "Zalvik Voice runs neural speech synthesis, voice cloning, stem separation, and transcription locally on Apple Silicon."

    with tempfile.TemporaryDirectory() as td:
        root = Path(td)

        # 1. KittenTTS Mini 0.8 (Apache-2.0 ONNX CPU)
        kitten = KittenTTSEngine()
        t0 = time.perf_counter()
        kitten.load()
        kitten_cold_s = round(time.perf_counter() - t0, 3)

        kitten_wav = str(root / "kitten.wav")
        t1 = time.perf_counter()
        k_syn = kitten.synthesize(text=sample_text, output_wav_path=kitten_wav, voice="Jasper", speed=1.0)
        k_elapsed = round(time.perf_counter() - t1, 3)
        results["benchmarks"]["kitten_tts_mini"] = {
            "cold_load_s": kitten_cold_s,
            "synthesis_s": k_elapsed,
            "audio_duration_s": k_syn["duration_s"],
            "speed_x_realtime": round(k_syn["duration_s"] / k_elapsed, 2) if k_elapsed > 0 else 0,
            "rss_after_mb": _rss_mb(),
        }
        kitten.unload()

        # 2. OmniVoice 0.6B (Apple MLX bfloat16)
        omni = OmniVoiceMLXEngine(precision="bfloat16")
        t2 = time.perf_counter()
        omni.load()
        omni_cold_s = round(time.perf_counter() - t2, 3)

        # Clone encode from kitten wav -> 3s reference
        npz_path = str(root / "ref.npz")
        ref_clip = str(root / "ref.wav")
        t_enc = time.perf_counter()
        enc_res = omni.encode_voice_clone_prompt(
            ref_audio_path=kitten_wav,
            ref_text=sample_text,
            prompt_out_path=npz_path,
            preview_wav_out_path=ref_clip,
        )
        enc_elapsed = round(time.perf_counter() - t_enc, 3)

        omni_wav = str(root / "omni.wav")
        t_syn = time.perf_counter()
        o_syn = omni.synthesize(
            text=sample_text,
            output_wav_path=omni_wav,
            language="en",
            prompt_path=npz_path,
            ref_text=sample_text,
            num_steps=16,
            speed=1.0,
        )
        o_elapsed = round(time.perf_counter() - t_syn, 3)

        mlx_active = mlx_peak = 0.0
        try:
            import mlx.core as mx
            mlx_active = round(mx.get_active_memory() / (1024 * 1024), 1)
            mlx_peak = round(mx.get_peak_memory() / (1024 * 1024), 1)
        except Exception:
            pass

        results["benchmarks"]["omnivoice_mlx_bf16"] = {
            "cold_load_s": omni_cold_s,
            "clone_encode_s": enc_elapsed,
            "synthesis_16step_s": o_elapsed,
            "audio_duration_s": o_syn["duration_s"],
            "speed_x_realtime": round(o_syn["duration_s"] / o_elapsed, 2) if o_elapsed > 0 else 0,
            "rss_after_mb": _rss_mb(),
            "peak_rss_mb": _peak_rss_mb(),
            "mlx_active_mb": mlx_active,
            "mlx_peak_mb": mlx_peak,
        }
        omni.unload()

        # 3. Parakeet TDT v3 INT8 ASR
        t_asr = time.perf_counter()
        asr_res = transcribe_reference(audio_path=omni_wav, model_id="sherpa-parakeet-v3", auto_trim_long=False)
        asr_elapsed = round(time.perf_counter() - t_asr, 3)
        results["benchmarks"]["sherpa_parakeet_v3"] = {
            "elapsed_s": asr_elapsed,
            "audio_duration_s": o_syn["duration_s"],
            "speed_x_realtime": round(o_syn["duration_s"] / asr_elapsed, 2) if asr_elapsed > 0 else 0,
            "transcript_preview": (asr_res.get("text") or "")[:120],
        }

        # 4. DSP Operations (Noise Removal + Stem Separation)
        t_dn = time.perf_counter()
        remove_background_noise(omni_wav, str(root / "denoised.wav"))
        dn_elapsed = round(time.perf_counter() - t_dn, 3)

        t_st = time.perf_counter()
        separate_vocals_and_accompaniment(omni_wav, str(root / "vocals.wav"), str(root / "music.wav"))
        st_elapsed = round(time.perf_counter() - t_st, 3)

        results["benchmarks"]["audio_dsp"] = {
            "denoise_afftdn_s": dn_elapsed,
            "stft_stem_separation_s": st_elapsed,
            "clip_duration_s": o_syn["duration_s"],
        }

    def _redact(obj):
        home_str = str(Path.home())
        if isinstance(obj, dict):
            return {k: _redact(v) for k, v in obj.items()}
        if isinstance(obj, list):
            return [_redact(v) for v in obj]
        if isinstance(obj, str):
            s = obj.replace(home_str, "~")
            if "VoiceStudio" in s:
                s = "~/Library/Application Support/ZalvikVoice/runtime/.venv/bin/python"
            return s
        return obj

    out_dir = ROOT / "benchmarks"
    out_dir.mkdir(parents=True, exist_ok=True)
    (out_dir / "m5_16gb_results.json").write_text(json.dumps(_redact(results), indent=2), encoding="utf-8")

    b = results["benchmarks"]
    md = f"""# Zalvik Voice Reproducible Apple Silicon Benchmark Report

- **Chip**: {results['chip_brand']} ({results['hardware']['system_ram_gb']} GB RAM)
- **Active Compute**: {results['hardware']['active_device']}
- **Process Peak RSS**: {b['omnivoice_mlx_bf16']['peak_rss_mb']} MB

| Workload | Cold Load (s) | Run Time (s) | Clip Length (s) | Speed | Peak / MLX Mem |
|---|---:|---:|---:|---:|---|
| KittenTTS Mini 0.8 (ONNX CPU) | {b['kitten_tts_mini']['cold_load_s']} | {b['kitten_tts_mini']['synthesis_s']} | {b['kitten_tts_mini']['audio_duration_s']} | {b['kitten_tts_mini']['speed_x_realtime']}x RT | {b['kitten_tts_mini']['rss_after_mb']} MB RSS |
| OmniVoice 0.6B Cloning (MLX bf16, 16 steps) | {b['omnivoice_mlx_bf16']['cold_load_s']} | {b['omnivoice_mlx_bf16']['synthesis_16step_s']} | {b['omnivoice_mlx_bf16']['audio_duration_s']} | {b['omnivoice_mlx_bf16']['speed_x_realtime']}x RT | {b['omnivoice_mlx_bf16']['mlx_peak_mb']} MB MLX / {b['omnivoice_mlx_bf16']['rss_after_mb']} MB RSS |
| Parakeet TDT v3 INT8 ASR | — | {b['sherpa_parakeet_v3']['elapsed_s']} | {b['sherpa_parakeet_v3']['audio_duration_s']} | {b['sherpa_parakeet_v3']['speed_x_realtime']}x RT | Offline INT8 |
| Noise Removal (`afftdn`) | — | {b['audio_dsp']['denoise_afftdn_s']} | {b['audio_dsp']['clip_duration_s']} | — | Subprocess FFmpeg |
| STFT Stem Separation | — | {b['audio_dsp']['stft_stem_separation_s']} | {b['audio_dsp']['clip_duration_s']} | — | SciPy STFT |
"""
    (out_dir / "BENCHMARK_REPORT.md").write_text(md, encoding="utf-8")
    print(md)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
