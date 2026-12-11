#!/usr/bin/env python3
"""Comprehensive automated verification for Zalvik Voice bundled backend, DSP FX, & LAN API."""
from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
import time
import urllib.request
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VENV_PY = sys.executable
APP_WORKER = ROOT / "dist" / "Zalvik Voice.app" / "Contents" / "Resources" / "backend" / "worker.py"
WORKER = str(APP_WORKER if APP_WORKER.exists() else (ROOT / "backend" / "worker.py"))
DEMO_WAV = None  # Generated dynamically via KittenTTS inside temp dir for full portability


class Client:
    def __init__(self):
        env = os.environ.copy()
        env["PYTHONDONTWRITEBYTECODE"] = "1"
        env["PYTHONUNBUFFERED"] = "1"
        self.proc = subprocess.Popen(
            [VENV_PY, "-B", WORKER],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            env=env,
            bufsize=0,
        )
        self.seq = 0
        self.ready = self._read()
        assert self.ready["type"] == "ready"

    def _read(self) -> dict:
        assert self.proc.stdout is not None
        line = self.proc.stdout.readline()
        if not line:
            err = self.proc.stderr.read().decode("utf-8", errors="replace") if self.proc.stderr else ""
            raise RuntimeError(f"Worker EOF: {err}")
        return json.loads(line.decode("utf-8"))

    def call(self, op: str, params: dict | None = None) -> dict:
        self.seq += 1
        rid = str(self.seq)
        assert self.proc.stdin is not None
        self.proc.stdin.write((json.dumps({"id": rid, "op": op, "params": params or {}}) + "\n").encode("utf-8"))
        self.proc.stdin.flush()
        while True:
            frame = self._read()
            if frame.get("id") == rid:
                if frame.get("type") == "error":
                    raise RuntimeError(frame["message"])
                if frame.get("type") == "result":
                    return frame["data"]

    def close(self):
        try:
            self.call("shutdown")
        except Exception:
            pass
        self.proc.wait(timeout=10)


def wav_dur(path: Path) -> float:
    with wave.open(str(path), "rb") as wf:
        assert wf.getframerate() == 24000
        return wf.getnframes() / 24000.0


def main() -> int:
    c = Client()
    try:
        tts_ready = [m["id"] for m in c.ready["data"]["tts_models"] if m["ready"]]
        asr_ready = [m["id"] for m in c.ready["data"]["asr_models"] if m["ready"]]
        tr_ready = [m["id"] for m in c.ready["data"]["translation_models"] if m["ready"]]
        print("1. Discovery:", {"tts": tts_ready, "asr": asr_ready, "translation": tr_ready})
        assert "omnivoice-mlx" in tts_ready and "kitten-tts-mini" in tts_ready

        with tempfile.TemporaryDirectory() as td:
            tdp = Path(td)

            # 2. KittenTTS + pronunciation glossary + mastering
            k_wav = tdp / "kitten.wav"
            k_res = c.call("synthesize", {
                "engine_id": "kitten-tts-mini",
                "kitten_voice": "Jasper",
                "text": "Introducing Zalvik Voice. [pause 250ms] Fast Apache two synthesis.",
                "output_wav_path": str(k_wav),
                "pronunciation_rules": [{"term": "Zalvik", "replacement": "Zall-vik"}],
                "master_audio": True,
            })
            print("2. KittenTTS:", round(wav_dur(k_wav), 2), "s in", k_res["generation_time_s"], "s · QC:", k_res.get("qc"))
            assert wav_dur(k_wav) > 2.0 and "qc" in k_res and "rms_db" in k_res["qc"]

            # 3. Multi-speaker dialogue with OmniVoice design
            d_wav = tdp / "dialogue.wav"
            d_res = c.call("synthesize_dialogue", {
                "script": "[Host]: Welcome to Zalvik Voice.\n[Guest]: All pro tools run free on Apple Silicon.",
                "speaker_map": {
                    "Host": {"instruct": "male, middle-aged, low pitch", "language": "en"},
                    "Guest": {"instruct": "female, young adult, moderate pitch", "language": "en"},
                },
                "output_wav_path": str(d_wav),
                "num_steps": 16,
            })
            print("3. Dialogue:", round(wav_dur(d_wav), 2), "s, turns:", d_res["turns"], "QC:", d_res.get("qc"))
            assert d_res["turns"] == 2 and wav_dur(d_wav) > 3.0 and "qc" in d_res

            # 4. Subtitle SRT/VTT + structured segments
            tr = c.call("transcribe", {"audio_path": str(k_wav), "model_id": "sherpa-parakeet-v3", "auto_trim_long": False})
            assert "WEBVTT" in tr["vtt"] and "-->" in tr["srt"] and len(tr["segments"]) >= 1
            print("4. Subtitles & Segments:", len(tr["segments"]), "segments;", tr["text"][:60])

            # 5. NLLB offline translation
            nllb = c.call("translate", {"text": "Welcome to Zalvik Voice.", "src_lang": "English", "tgt_lang": "Hindi"})
            print("5. NLLB EN->HI:", nllb["translated_text"])
            assert len(nllb["translated_text"]) > 4

            # 6. Voice Acoustic Profiler
            prof_rep = c.call("analyze_voice", {"source_path": str(k_wav), "transcribe": False})
            assert prof_rep["estimated_f0_hz"] > 50 and "suggested_instruct" in prof_rep
            print("6. Acoustic Profiler:", prof_rep["estimated_f0_hz"], "Hz ->", prof_rep["suggested_instruct"])

            # 7. Studio FX & Pitch Shift
            fx_wav = tdp / "fx_pitched.wav"
            fx_res = c.call("apply_fx", {
                "source_path": str(k_wav),
                "out_wav_path": str(fx_wav),
                "preset": "broadcast_warm",
                "pitch_semitones": 1.5,
                "trim_silence": True,
            })
            assert fx_wav.exists() and wav_dur(fx_wav) > 1.5
            print("7. FX & Pitch Shift:", fx_res["duration_s"], "s RMS:", fx_res["rms_db"], "dB")

            # 8. Audiobook Stitch
            book_wav = tdp / "audiobook.wav"
            book_res = c.call("stitch_audio", {"wav_paths": [str(k_wav), str(d_wav)], "out_wav_path": str(book_wav), "pause_ms": 400})
            assert book_wav.exists() and wav_dur(book_wav) > wav_dur(k_wav) + wav_dur(d_wav)
            print("8. Audiobook Stitch:", book_res["duration_s"], "s")

            # 9. Speech-to-Speech Voice Convert
            conv_wav = tdp / "converted.wav"
            conv_res = c.call("voice_convert", {
                "source_path": str(k_wav),
                "output_wav_path": str(conv_wav),
                "asr_model_id": "sherpa-parakeet-v3",
                "engine_id": "kitten-tts-mini",
                "kitten_voice": "Bella",
            })
            assert conv_wav.exists() and wav_dur(conv_wav) > 1.5
            print("9. Speech-to-Speech Convert:", conv_res["duration_s"], "s")

            # 10. Export M4A
            m4a = tdp / "audiobook.m4a"
            c.call("export_audio", {"wav_path": str(book_wav), "out_path": str(m4a), "format": "m4a"})
            assert m4a.exists() and m4a.stat().st_size > 5000
            print("10. M4A export size:", m4a.stat().st_size)

            # 11. Local HTTP API & Mobile Companion UI
            c.call("start_server", {"host": "127.0.0.1", "port": 18765})
            time.sleep(1.2)
            html = urllib.request.urlopen("http://127.0.0.1:18765/").read().decode("utf-8")
            assert "Zalvik Voice" in html
            req = urllib.request.Request(
                "http://127.0.0.1:18765/v1/audio/speech",
                data=json.dumps({"input": "Local API check.", "voice": "kitten:Bella", "fx_preset": "broadcast_warm", "response_format": "wav"}).encode("utf-8"),
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            audio_bytes = urllib.request.urlopen(req).read()
            assert audio_bytes[:4] == b"RIFF" and len(audio_bytes) > 10000
            print("11. Local API /v1/audio/speech & Mobile UI verified:", len(audio_bytes), "bytes")
            c.call("stop_server")

        print("ALL ZALVIK VOICE BACKEND, FX, AUDIOBOOK & API CHECKS PASSED!")
        return 0
    finally:
        c.close()


if __name__ == "__main__":
    raise SystemExit(main())
