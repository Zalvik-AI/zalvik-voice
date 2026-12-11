"""Apple MLX-accelerated OmniVoice TTS engine (clean-room Apache-2.0 wrapper)."""
from __future__ import annotations

import gc
import json
import logging
import math
import os
import subprocess
import tempfile
import threading
import time
from pathlib import Path
from typing import Callable, Optional

import mlx.core as mx
import mlx.nn as nn
import numpy as np
import soundfile as sf

from audio_fx import crossfade_concat, highpass_80hz, normalize_broadcast, trim_silence_gentle, write_wav
from chunker import chunk_script
from model_discovery import discover_ffmpeg, discover_omnivoice
from pronunciation import apply_pronunciation_rules

logger = logging.getLogger("zalvikstudio.tts")

SAMPLE_RATE = 24000
MAX_REF_SECONDS = 20.0


class CancelledError(RuntimeError):
    """Raised when the user cancels generation."""


def _validate_instruct(instruct: Optional[str]) -> str:
    if not instruct or not instruct.strip() or instruct.strip().lower() == "none":
        return "None"
    items = [x.strip().lower() for x in instruct.split(",") if x.strip()]
    return ", ".join(items) if items else "None"


def load_audio_24k(
    audio_path: str,
    start_s: Optional[float] = None,
    end_s: Optional[float] = None,
) -> np.ndarray:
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
            cmd.extend(["-i", str(path), "-ac", "1", "-ar", str(SAMPLE_RATE), "-f", "wav", tmp.name])
            proc = subprocess.run(cmd, capture_output=True, text=True)
            if proc.returncode == 0:
                wav, _ = sf.read(tmp.name, dtype="float32")
                if wav.ndim > 1:
                    wav = wav.mean(axis=1)
                return wav

    wav, sr = sf.read(str(path), dtype="float32")
    if wav.ndim > 1:
        wav = wav.mean(axis=1)
    if start_s is not None or end_s is not None:
        s_idx = max(0, int((start_s or 0.0) * sr))
        e_idx = int(end_s * sr) if end_s is not None else len(wav)
        wav = wav[s_idx:e_idx]
    if sr != SAMPLE_RATE and len(wav) > 0:
        from mlx_audio.codec.models.higgs_audio.higgs_audio import _sinc_resample

        wav = _sinc_resample(wav, sr, SAMPLE_RATE).astype(np.float32)
    return wav


class OmniVoiceMLXEngine:
    def __init__(self, precision: str = "bfloat16"):
        self.precision = precision
        self.model = None
        self.audio_tokenizer = None
        self.text_tokenizer = None
        self.duration_estimator = None
        self.model_dir: Optional[str] = None
        self.tokenizer_dir: Optional[str] = None
        self.load_time_s: Optional[float] = None
        self._lock = threading.Lock()

    @property
    def is_loaded(self) -> bool:
        return self.model is not None and self.audio_tokenizer is not None

    def set_precision(self, precision: str) -> None:
        if precision not in ("bfloat16", "float16", "float32"):
            raise ValueError(f"Unsupported MLX precision: {precision}")
        if precision != self.precision:
            self.unload()
            self.precision = precision

    def load(self, progress_cb: Optional[Callable[[str], None]] = None) -> None:
        with self._lock:
            if self.is_loaded:
                return
            os.environ["HF_HUB_OFFLINE"] = "1"
            os.environ["TRANSFORMERS_OFFLINE"] = "1"

            info = discover_omnivoice()
            if not info.ready or not info.snapshot_path or not info.extra_path:
                raise RuntimeError(
                    "OmniVoice model files were not found locally. Install k2-fsa/OmniVoice in Setup / Model Manager."
                )

            t0 = time.perf_counter()
            if progress_cb:
                progress_cb("Loading OmniVoice weights onto Apple Silicon GPU...")

            from transformers import AutoTokenizer
            from mlx_audio.codec.models.higgs_audio.higgs_audio import (
                HiggsAudioConfig,
                HiggsAudioTokenizer,
            )
            from mlx_audio.tts.models.omnivoice.duration import RuleDurationEstimator
            from mlx_audio.tts.models.omnivoice.omnivoice import Model, OmniVoiceConfig

            model_dir = Path(info.snapshot_path)
            tok_dir = Path(info.extra_path)

            raw_cfg = json.loads((model_dir / "config.json").read_text())
            config = OmniVoiceConfig.from_dict(raw_cfg)
            model = Model(config)

            target_dtype = {
                "bfloat16": mx.bfloat16,
                "float16": mx.float16,
                "float32": mx.float32,
            }[self.precision]

            raw_weights = dict(mx.load(str(model_dir / "model.safetensors")))
            sanitized = model.sanitize(raw_weights)
            del raw_weights
            if target_dtype != mx.float32:
                sanitized = {
                    k: v.astype(target_dtype) if v.dtype == mx.float32 else v
                    for k, v in sanitized.items()
                }
            model.load_weights(list(sanitized.items()))
            del sanitized
            mx.eval(model.parameters())

            if progress_cb:
                progress_cb("Loading HiggsAudioV2 acoustic codec...")

            tok_cfg = HiggsAudioConfig.from_dict(json.loads((tok_dir / "config.json").read_text()))
            audio_tok = HiggsAudioTokenizer(tok_cfg)
            if tok_cfg.semantic_model_config is not None:
                audio_tok._init_encode_modules()
            tok_raw = dict(mx.load(str(tok_dir / "model.safetensors")))
            tok_sanitized = audio_tok.sanitize(tok_raw)
            del tok_raw
            audio_tok.load_weights(list(tok_sanitized.items()))
            del tok_sanitized
            mx.eval(audio_tok.parameters())

            text_tok = AutoTokenizer.from_pretrained(str(model_dir), local_files_only=True)

            self.model = model
            self.audio_tokenizer = audio_tok
            self.text_tokenizer = text_tok
            self.duration_estimator = RuleDurationEstimator()
            self.model_dir = str(model_dir)
            self.tokenizer_dir = str(tok_dir)
            self.load_time_s = round(time.perf_counter() - t0, 3)
            mx.clear_cache()

    def unload(self) -> None:
        with self._lock:
            self.model = None
            self.audio_tokenizer = None
            self.text_tokenizer = None
            self.duration_estimator = None
            self.load_time_s = None
            gc.collect()
            mx.clear_cache()

    def encode_voice_clone_prompt(
        self,
        ref_audio_path: str,
        ref_text: str,
        prompt_out_path: str,
        preview_wav_out_path: Optional[str] = None,
        clip_start_s: Optional[float] = None,
        clip_end_s: Optional[float] = None,
    ) -> dict:
        self.load()
        assert self.audio_tokenizer is not None
        t0 = time.perf_counter()
        mono = load_audio_24k(ref_audio_path, start_s=clip_start_s, end_s=clip_end_s)
        dur_s = len(mono) / float(SAMPLE_RATE)
        if dur_s < 0.5:
            raise ValueError("Reference audio clip must be at least 0.5 seconds long.")
        if dur_s > MAX_REF_SECONDS:
            raise ValueError(
                f"Reference clip is {dur_s:.1f}s (> {MAX_REF_SECONDS:.0f}s limit). Trim to 3–15s or run Auto-Trim."
            )

        rms = float(np.sqrt(np.mean(mono**2)))
        if rms < 1e-5:
            raise ValueError("Reference audio is silent or contains no usable speech.")
        if rms < 0.1:
            mono = mono * (0.1 / rms)

        from mlx_audio.tts.models.omnivoice.utils import _remove_silence

        trimmed = _remove_silence(mono, SAMPLE_RATE)
        if len(trimmed) < int(0.4 * SAMPLE_RATE):
            trimmed = mono
        trimmed_rms = float(np.sqrt(np.mean(trimmed**2)))
        trimmed_dur = len(trimmed) / float(SAMPLE_RATE)

        wav_mx = mx.array(trimmed)[None, :, None]
        tokens = self.audio_tokenizer.encode(wav_mx)[0]
        mx.eval(tokens)
        tokens_np = np.array(tokens, dtype=np.int32)

        Path(prompt_out_path).parent.mkdir(parents=True, exist_ok=True)
        np.savez(
            prompt_out_path,
            ref_tokens=tokens_np,
            ref_rms=np.array([trimmed_rms], dtype=np.float32),
            ref_duration=np.array([trimmed_dur], dtype=np.float32),
            ref_text=np.array([ref_text.strip()]),
        )
        if preview_wav_out_path:
            write_wav(preview_wav_out_path, trimmed, SAMPLE_RATE)

        mx.clear_cache()
        return {
            "prompt_path": prompt_out_path,
            "preview_wav_path": preview_wav_out_path,
            "ref_duration_s": round(trimmed_dur, 2),
            "ref_rms": round(trimmed_rms, 4),
            "token_frames": int(tokens_np.shape[0]),
            "encode_s": round(time.perf_counter() - t0, 3),
        }

    def _estimate_target_len(
        self,
        text: str,
        ref_text: Optional[str],
        num_ref_tokens: Optional[int],
        speed: float,
    ) -> int:
        assert self.duration_estimator is not None
        if ref_text and ref_text.strip() and num_ref_tokens and num_ref_tokens > 0:
            est = self.duration_estimator.estimate_duration(
                text, ref_text.strip(), float(num_ref_tokens)
            )
        else:
            est = self.duration_estimator.estimate_duration(text, "Nice to meet you.", 25.0) * 1.12
        if speed > 0 and speed != 1.0:
            est = est / speed
        return max(12, int(math.ceil(est)))

    def _iterative_unmask_cancellable(
        self,
        cond_input_ids: mx.array,
        cond_audio_mask: mx.array,
        target_len: int,
        num_steps: int,
        guidance_scale: float,
        class_temperature: float,
        position_temperature: float,
        layer_penalty_factor: float,
        t_shift: float,
        cancel_event: threading.Event,
        step_cb: Optional[Callable[[int, int], None]] = None,
    ) -> mx.array:
        from mlx_audio.tts.models.omnivoice.generation import (
            _filter_top_k,
            _get_time_steps,
            _gumbel_noise,
        )

        assert self.model is not None
        C = self.model.config.num_audio_codebook
        mask_id = self.model.config.audio_mask_id
        V = self.model.config.audio_vocab_size
        c_len = cond_input_ids.shape[1]
        uncond_input_ids = cond_input_ids[:, -target_len:, :]
        uncond_audio_mask = cond_audio_mask[:, -target_len:]
        layer_ids = mx.arange(C, dtype=mx.float32)
        timesteps = _get_time_steps(num_steps, t_shift)
        total_mask = target_len * C
        mask_token_mask = mx.arange(V) == mask_id

        for step in range(num_steps):
            if cancel_event.is_set():
                raise CancelledError("Generation cancelled by user.")
            logits_all = self.model(cond_input_ids, cond_audio_mask)
            logits_cond = logits_all[:, c_len - target_len :, :, :]
            if guidance_scale != 0:
                logits_uncond_all = self.model(uncond_input_ids, uncond_audio_mask)
                logits_uncond = logits_uncond_all[:, :target_len, :, :]
                c_lp = nn.log_softmax(logits_cond, axis=-1)
                u_lp = nn.log_softmax(logits_uncond, axis=-1)
                log_probs = nn.log_softmax(c_lp + guidance_scale * (c_lp - u_lp), axis=-1)
            else:
                log_probs = nn.log_softmax(logits_cond, axis=-1)
            log_probs = mx.where(mask_token_mask, -float("inf"), log_probs)[0]

            if class_temperature > 0.0:
                filtered = _filter_top_k(log_probs, ratio=0.1)
                new_tokens = mx.argmax(_gumbel_noise(filtered, class_temperature), axis=-1)
            else:
                new_tokens = mx.argmax(log_probs, axis=-1)

            confidence = mx.max(log_probs, axis=-1) - layer_ids * layer_penalty_factor
            if position_temperature > 0.0:
                confidence = _gumbel_noise(confidence, position_temperature)

            dt = timesteps[step + 1] - timesteps[step]
            k = total_mask if step == num_steps - 1 else max(1, math.ceil(total_mask * dt))

            current_tokens = cond_input_ids[0, c_len - target_len :, :]
            still_masked = current_tokens == mask_id
            score = mx.where(still_masked, confidence, mx.array(-float("inf")))
            rank = mx.argsort(mx.argsort(-score.reshape(-1)))
            reveal = (rank < k).reshape(target_len, C) & still_masked

            updated = mx.where(reveal, new_tokens, current_tokens)
            mx.eval(updated)

            prefix = cond_input_ids[:, : c_len - target_len, :]
            cond_input_ids = mx.concatenate([prefix, updated[None]], axis=1)
            uncond_input_ids = updated[None]

            if step_cb:
                step_cb(step + 1, num_steps)

        tokens = cond_input_ids[0, c_len - target_len :, :]
        return mx.where(tokens == mask_id, mx.zeros_like(tokens), tokens)

    def synthesize_array(
        self,
        *,
        text: str,
        language: str = "None",
        instruct: Optional[str] = None,
        prompt_path: Optional[str] = None,
        ref_audio_path: Optional[str] = None,
        ref_text: Optional[str] = None,
        num_steps: int = 32,
        guidance_scale: float = 2.0,
        speed: float = 1.0,
        class_temperature: float = 0.0,
        position_temperature: float = 5.0,
        seed: Optional[int] = None,
        pronunciation_rules: Optional[list[dict]] = None,
        master_audio: bool = True,
        cancel_event: Optional[threading.Event] = None,
        progress_cb: Optional[Callable[[dict], None]] = None,
    ) -> tuple[np.ndarray, int]:
        if cancel_event is None:
            cancel_event = threading.Event()

        def emit(stage: str, message: str, percent: float, chunk: int = 0, total_chunks: int = 1):
            if progress_cb:
                progress_cb({
                    "stage": stage,
                    "message": message,
                    "percent": round(percent, 1),
                    "chunk": chunk,
                    "total_chunks": total_chunks,
                })

        emit("loading", "Loading OmniVoice onto Apple Silicon GPU...", 2.0)
        self.load(progress_cb=lambda msg: emit("loading", msg, 5.0))
        if cancel_event.is_set():
            raise CancelledError("Generation cancelled by user.")

        assert self.model is not None and self.audio_tokenizer is not None and self.text_tokenizer is not None
        if seed is not None:
            mx.random.seed(int(seed))

        ref_tokens_mx: Optional[mx.array] = None
        resolved_ref_text: Optional[str] = ref_text.strip() if ref_text and ref_text.strip() else None
        num_ref_tokens: Optional[int] = None
        ref_rms: Optional[float] = None

        if prompt_path and Path(prompt_path).exists():
            data = np.load(prompt_path, allow_pickle=False)
            ref_tokens_np = data["ref_tokens"]
            ref_tokens_mx = mx.array(ref_tokens_np, dtype=mx.int32)
            num_ref_tokens = int(ref_tokens_np.shape[0])
            if "ref_rms" in data:
                ref_rms = float(data["ref_rms"][0])
            if not resolved_ref_text and "ref_text" in data:
                resolved_ref_text = str(data["ref_text"][0]).strip() or None
        elif ref_audio_path:
            if not resolved_ref_text:
                raise ValueError("Voice cloning requires a matching reference transcript.")
            emit("encoding", "Encoding reference voice...", 8.0)
            with tempfile.NamedTemporaryFile(suffix=".npz", delete=True) as tmp_npz:
                enc_info = self.encode_voice_clone_prompt(
                    ref_audio_path=ref_audio_path,
                    ref_text=resolved_ref_text,
                    prompt_out_path=tmp_npz.name,
                )
                data = np.load(tmp_npz.name, allow_pickle=False)
                ref_tokens_np = data["ref_tokens"]
                ref_tokens_mx = mx.array(ref_tokens_np, dtype=mx.int32)
                num_ref_tokens = int(ref_tokens_np.shape[0])
                ref_rms = float(enc_info["ref_rms"])

        has_ref = ref_tokens_mx is not None
        instruct_str = "None" if has_ref else _validate_instruct(instruct)
        lang_str = language.strip() if language and language.strip() else "None"

        processed_text = apply_pronunciation_rules(text, pronunciation_rules or [])
        chunks = chunk_script(processed_text, max_chars=240)
        if not chunks:
            raise ValueError("Input script is empty.")

        total_chunks = len(chunks)
        audio_segments: list[np.ndarray] = []
        pauses_ms: list[int] = []

        for idx, ch in enumerate(chunks):
            if cancel_event.is_set():
                raise CancelledError("Generation cancelled by user.")
            chunk_num = idx + 1
            style_ids, text_ids = self.model._tokenize_style_and_text(
                text=ch.text,
                language=lang_str,
                instruct=instruct_str,
                text_tokenizer=self.text_tokenizer,
                denoise=has_ref,
                ref_text=resolved_ref_text if has_ref else None,
            )
            target_len = self._estimate_target_len(
                ch.text,
                resolved_ref_text if has_ref else None,
                num_ref_tokens if has_ref else None,
                speed=speed,
            )
            inputs = self.model._prepare_inference_inputs(
                style_ids, text_ids, target_len, ref_tokens_mx
            )

            def on_step(step: int, total_s: int, _idx=idx):
                base = 10.0 + (_idx / total_chunks) * 85.0
                span = 85.0 / total_chunks
                emit(
                    "synthesizing",
                    f"Generating chunk {chunk_num}/{total_chunks} (step {step}/{total_s})",
                    base + (step / max(1, total_s)) * span,
                    chunk=chunk_num,
                    total_chunks=total_chunks,
                )

            tokens = self._iterative_unmask_cancellable(
                cond_input_ids=inputs["input_ids"],
                cond_audio_mask=inputs["audio_mask"],
                target_len=target_len,
                num_steps=num_steps,
                guidance_scale=guidance_scale,
                class_temperature=class_temperature,
                position_temperature=position_temperature,
                layer_penalty_factor=5.0,
                t_shift=0.1,
                cancel_event=cancel_event,
                step_cb=on_step,
            )
            emit("decoding", f"Decoding chunk {chunk_num}/{total_chunks}...", 10.0 + ((idx + 0.95) / total_chunks) * 85.0, chunk=chunk_num, total_chunks=total_chunks)
            wav_mx = self.audio_tokenizer.decode(tokens).astype(mx.float32)
            mx.eval(wav_mx)
            wav_np = np.array(wav_mx, dtype=np.float32).squeeze()
            wav_np = trim_silence_gentle(wav_np, SAMPLE_RATE)

            if master_audio:
                wav_np = highpass_80hz(wav_np, SAMPLE_RATE)
                wav_np = normalize_broadcast(wav_np, target_rms=ref_rms if (ref_rms and ref_rms > 0.05) else 0.14)
            elif ref_rms and ref_rms > 0:
                cur_rms = float(np.sqrt(np.mean(wav_np**2))) if len(wav_np) else 0.0
                if cur_rms > 1e-4:
                    wav_np = wav_np * min(2.5, max(0.4, ref_rms / cur_rms))

            audio_segments.append(wav_np)
            pauses_ms.append(ch.pause_after_ms)
            mx.clear_cache()

        return crossfade_concat(audio_segments, pauses_ms, SAMPLE_RATE), total_chunks

    def synthesize(
        self,
        *,
        text: str,
        output_wav_path: str,
        **kwargs,
    ) -> dict:
        t_start = time.perf_counter()
        progress_cb = kwargs.get("progress_cb")
        combined, total_chunks = self.synthesize_array(text=text, **kwargs)
        if progress_cb:
            progress_cb({"stage": "saving", "message": "Saving 24 kHz WAV...", "percent": 98.0, "chunk": total_chunks, "total_chunks": total_chunks})
        duration_s = write_wav(output_wav_path, combined, SAMPLE_RATE)
        elapsed_s = round(time.perf_counter() - t_start, 3)
        return {
            "wav_path": output_wav_path,
            "sample_rate": SAMPLE_RATE,
            "duration_s": duration_s,
            "generation_time_s": elapsed_s,
            "rtf": round(duration_s / elapsed_s, 3) if elapsed_s > 0 else 0.0,
            "chunks": total_chunks,
            "mlx_peak_mb": round(mx.get_peak_memory() / (1024 * 1024), 1),
            "precision": self.precision,
            "engine": "omnivoice-mlx",
        }
