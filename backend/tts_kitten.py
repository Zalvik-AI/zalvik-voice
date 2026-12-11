"""Clean-room KittenTTS Mini 0.8 ONNX engine (Apache-2.0, fast CPU inference)."""
from __future__ import annotations

import gc
import logging
import os
import threading
import time
from typing import Callable, Optional

import numpy as np

from audio_fx import crossfade_concat, highpass_80hz, normalize_broadcast, trim_silence_gentle, write_wav
from chunker import chunk_script
from model_discovery import discover_kittentts
from pronunciation import apply_pronunciation_rules

logger = logging.getLogger("zalvikstudio.kitten")

KITTEN_VOICES = ["Bella", "Jasper", "Luna", "Bruno", "Rosie", "Hugo", "Kiki", "Leo"]


class KittenTTSEngine:
    def __init__(self):
        self.model = None
        self.load_time_s: Optional[float] = None
        self._lock = threading.Lock()

    @property
    def is_loaded(self) -> bool:
        return self.model is not None

    def load(self) -> None:
        with self._lock:
            if self.model is not None:
                return
            info = discover_kittentts()
            if not info.ready:
                raise RuntimeError(
                    "KittenTTS Mini 0.8 is not downloaded locally. Install it in Setup / Model Manager."
                )
            os.environ["HF_HUB_OFFLINE"] = "1"
            os.environ["TRANSFORMERS_OFFLINE"] = "1"
            t0 = time.perf_counter()
            from kittentts import KittenTTS

            self.model = KittenTTS(info.repo_id)
            self.load_time_s = round(time.perf_counter() - t0, 3)
            logger.info("KittenTTS Mini 0.8 loaded in %.2fs", self.load_time_s)

    def unload(self) -> None:
        with self._lock:
            self.model = None
            self.load_time_s = None
            gc.collect()

    def synthesize(
        self,
        *,
        text: str,
        output_wav_path: str,
        voice: str = "Jasper",
        speed: float = 1.0,
        pronunciation_rules: Optional[list[dict]] = None,
        master_audio: bool = True,
        cancel_event: Optional[threading.Event] = None,
        progress_cb: Optional[Callable[[dict], None]] = None,
    ) -> dict:
        if cancel_event is None:
            cancel_event = threading.Event()
        if progress_cb:
            progress_cb({"stage": "loading", "message": "Loading KittenTTS (Apache-2.0)...", "percent": 10.0, "chunk": 0, "total_chunks": 1})
        self.load()
        assert self.model is not None

        t0 = time.perf_counter()
        processed = apply_pronunciation_rules(text, pronunciation_rules or [])
        chunks = chunk_script(processed, max_chars=260)
        if not chunks:
            raise ValueError("Input script is empty.")

        chosen_voice = voice if voice in KITTEN_VOICES else "Jasper"
        segments: list[np.ndarray] = []
        pauses: list[int] = []
        total = len(chunks)

        for idx, ch in enumerate(chunks):
            if cancel_event.is_set():
                raise RuntimeError("Generation cancelled by user.")
            if progress_cb:
                progress_cb({
                    "stage": "synthesizing",
                    "message": f"KittenTTS synthesizing chunk {idx + 1}/{total}...",
                    "percent": round(15.0 + ((idx + 0.5) / total) * 80.0, 1),
                    "chunk": idx + 1,
                    "total_chunks": total,
                })
            wav = self.model.generate(ch.text, voice=chosen_voice, speed=float(speed))
            arr = np.asarray(wav, dtype=np.float32).squeeze()
            arr = trim_silence_gentle(arr, 24000)
            if master_audio:
                arr = highpass_80hz(arr, 24000)
                arr = normalize_broadcast(arr, target_rms=0.14)
            segments.append(arr)
            pauses.append(ch.pause_after_ms)

        combined = crossfade_concat(segments, pauses, 24000)
        duration_s = write_wav(output_wav_path, combined, 24000)
        elapsed_s = round(time.perf_counter() - t0, 3)

        return {
            "wav_path": output_wav_path,
            "sample_rate": 24000,
            "duration_s": duration_s,
            "generation_time_s": elapsed_s,
            "rtf": round(duration_s / elapsed_s, 3) if elapsed_s > 0 else 0.0,
            "chunks": total,
            "mlx_peak_mb": 0.0,
            "precision": "onnx-fp32",
            "engine": "kitten-tts-mini",
        }
