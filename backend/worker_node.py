#!/usr/bin/env python3
"""Standalone headless Zalvik Audio GPU/CPU Remote Worker Node (macOS / Linux / Windows / Docker)."""
from __future__ import annotations

import argparse
import os
import sys
import tempfile
import threading
from pathlib import Path
from typing import Optional

from fastapi import Depends, FastAPI, File, Form, Header, HTTPException, UploadFile
from fastapi.responses import JSONResponse, Response
from pydantic import BaseModel
import uvicorn

BACKEND_DIR = Path(__file__).resolve().parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from audio_fx import apply_studio_fx, export_audio_file, inspect_audio_qc
from hinglish_ssml import parse_ssml_to_engine_text, resolve_synthesis_language
from model_discovery import detect_compute_devices, discover_all
from tts_kitten import KittenTTSEngine
from tts_mlx import OmniVoiceMLXEngine


class RemoteSpeechRequest(BaseModel):
    model: str = "kitten-tts-mini"
    input: str
    voice: str = "kitten:Jasper"
    language: str = "None"
    speed: float = 1.0
    num_steps: int = 24
    instruct: Optional[str] = None
    fx_preset: Optional[str] = None
    response_format: str = "wav"


def create_worker_app(required_token: str = "") -> FastAPI:
    app = FastAPI(title="Zalvik Remote Compute Worker", version="1.0.0")
    lock = threading.Lock()
    kitten = KittenTTSEngine()
    omni: Optional[OmniVoiceMLXEngine] = None
    state = {"active_jobs": 0}

    def check_auth(authorization: Optional[str] = Header(None)):
        if not required_token:
            return
        if not authorization or authorization.strip() != f"Bearer {required_token}":
            raise HTTPException(status_code=401, detail="Invalid or missing worker Bearer token.")

    @app.get("/health", dependencies=[Depends(check_auth)])
    def health():
        hw = detect_compute_devices()
        disc = discover_all()
        ready_models = [m["id"] for m in disc["tts_models"] + disc["asr_models"] if m["ready"]]
        return {
            "status": "ok",
            "engine": "zalvik-remote-worker",
            "device": hw["active_device"],
            "ram_gb": hw["system_ram_gb"],
            "gpu_mem_mb": hw.get("gpu_mem_mb", 0.0),
            "models": ready_models,
            "active_jobs": state["active_jobs"],
        }

    @app.post("/v1/audio/speech", dependencies=[Depends(check_auth)])
    def speech(req: RemoteSpeechRequest):
        nonlocal omni
        if not req.input.strip():
            raise HTTPException(status_code=400, detail="Input text is empty.")
        state["active_jobs"] += 1
        try:
            parsed = parse_ssml_to_engine_text(req.input)
            clean_text = parsed["text"] or req.input
            eff_lang = resolve_synthesis_language(req.language, parsed)
            eff_speed = max(0.65, min(1.5, float(req.speed) * float(parsed.get("speed_multiplier", 1.0))))
            with tempfile.TemporaryDirectory() as td:
                wav_path = str(Path(td) / "remote.wav")
                with lock:
                    if req.voice.startswith("kitten:") or req.model == "kitten-tts-mini":
                        v_name = req.voice.split(":", 1)[1] if ":" in req.voice else req.voice
                        kitten.synthesize(text=clean_text, output_wav_path=wav_path, voice=v_name, speed=eff_speed)
                    else:
                        if omni is None:
                            omni = OmniVoiceMLXEngine(precision="bfloat16")
                        inst = req.instruct or "male, middle-aged, low pitch"
                        omni.synthesize(
                            text=clean_text,
                            output_wav_path=wav_path,
                            language=eff_lang,
                            instruct=inst,
                            num_steps=req.num_steps,
                            speed=eff_speed,
                        )
                if req.fx_preset and req.fx_preset not in ("raw", "studio_clean"):
                    apply_studio_fx(wav_path, wav_path, preset=req.fx_preset)
                fmt = req.response_format.lower()
                if fmt in ("mp3", "m4a", "flac"):
                    comp = str(Path(td) / f"remote.{fmt}")
                    export_audio_file(wav_path, comp, fmt=fmt)
                    return Response(content=Path(comp).read_bytes(), media_type="audio/mpeg" if fmt == "mp3" else "audio/mp4")
                return Response(content=Path(wav_path).read_bytes(), media_type="audio/wav")
        finally:
            state["active_jobs"] = max(0, state["active_jobs"] - 1)

    @app.post("/v1/audio/transcriptions", dependencies=[Depends(check_auth)])
    async def transcribe(
        file: UploadFile = File(...),
        model: str = Form("sherpa-parakeet-v3"),
        language: Optional[str] = Form(None),
    ):
        from asr_engine import transcribe_reference

        state["active_jobs"] += 1
        try:
            with tempfile.NamedTemporaryFile(suffix=Path(file.filename or "clip.wav").suffix, delete=True) as tmp:
                tmp.write(await file.read())
                tmp.flush()
                res = transcribe_reference(tmp.name, model_id=model, language=language, auto_trim_long=False)
                return JSONResponse({"text": res["text"], "language": res["language"], "segments": res["segments"]})
        finally:
            state["active_jobs"] = max(0, state["active_jobs"] - 1)

    return app


def main() -> int:
    parser = argparse.ArgumentParser(description="Run standalone Zalvik Remote Compute Worker")
    parser.add_argument("--host", default=os.environ.get("ZALVIK_WORKER_HOST", "127.0.0.1"))
    parser.add_argument("--port", type=int, default=int(os.environ.get("ZALVIK_WORKER_PORT", "8770")))
    parser.add_argument("--token", default=os.environ.get("ZALVIK_WORKER_TOKEN", ""))
    args = parser.parse_args()
    app = create_worker_app(required_token=args.token)
    uvicorn.run(app, host=args.host, port=args.port, log_level="info")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
