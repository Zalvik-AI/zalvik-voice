"""Declarative safe workflow recipe runner (zero shell execution, strictly whitelisted audio ops)."""
from __future__ import annotations

import json
from pathlib import Path
from typing import Any

from audio_fx import apply_studio_fx, export_audio_file, remove_background_noise
from hinglish_ssml import parse_ssml_to_engine_text

ALLOWED_STEPS = {"tts", "denoise", "fx", "export"}


def validate_workflow_recipe(recipe: dict[str, Any]) -> dict[str, Any]:
    if not isinstance(recipe, dict) or not isinstance(recipe.get("steps"), list):
        raise ValueError("Workflow recipe must be a JSON object with a 'steps' array.")
    for idx, step in enumerate(recipe["steps"]):
        if not isinstance(step, dict):
            raise ValueError(f"Step {idx} must be an object.")
        op = step.get("op")
        if op not in ALLOWED_STEPS:
            raise PermissionError(f"Disallowed workflow operation '{op}'. Allowed: {sorted(ALLOWED_STEPS)}")
    return recipe


def execute_safe_recipe(recipe: dict[str, Any], out_dir: Path, worker_server=None) -> dict[str, Any]:
    """Execute declarative audio steps cleanly inside out_dir (no command/shell evaluation)."""
    validate_workflow_recipe(recipe)
    out_dir.mkdir(parents=True, exist_ok=True)
    artifacts: list[dict[str, Any]] = []
    last_wav: str = ""

    for idx, step in enumerate(recipe["steps"], start=1):
        op = step["op"]
        if op == "tts":
            if worker_server is None:
                raise RuntimeError("Worker engine required for tts workflow step.")
            parsed = parse_ssml_to_engine_text(str(step.get("text", "")))
            out_wav = str((out_dir / f"step_{idx}.wav").resolve())
            voice = str(step.get("voice", "kitten:Jasper"))
            if voice.startswith("kitten:"):
                res = worker_server.kitten.synthesize(
                    text=parsed["text"],
                    output_wav_path=out_wav,
                    voice=voice.split(":", 1)[1],
                    speed=float(step.get("speed", parsed["speed_multiplier"])),
                )
            else:
                res = worker_server.engine.synthesize(
                    text=parsed["text"],
                    output_wav_path=out_wav,
                    language=str(step.get("language", parsed["recommended_engine_language"])),
                    instruct=step.get("instruct", "male, middle-aged, low pitch"),
                    num_steps=int(step.get("num_steps", 24)),
                    speed=float(step.get("speed", parsed["speed_multiplier"])),
                )
            last_wav = out_wav
            artifacts.append({"step": idx, "op": op, "wav_path": out_wav, **res})
        elif op == "denoise":
            src = str(step.get("source_path") or last_wav)
            out_wav = str((out_dir / f"step_{idx}_clean.wav").resolve())
            res = remove_background_noise(src, out_wav, noise_floor_db=float(step.get("noise_floor_db", -26.0)))
            last_wav = out_wav
            artifacts.append({"step": idx, "op": op, **res})
        elif op == "fx":
            src = str(step.get("source_path") or last_wav)
            out_wav = str((out_dir / f"step_{idx}_fx.wav").resolve())
            res = apply_studio_fx(src, out_wav, preset=str(step.get("preset", "broadcast_warm")))
            last_wav = out_wav
            artifacts.append({"step": idx, "op": op, **res})
        elif op == "export":
            src = str(step.get("source_path") or last_wav)
            fmt = str(step.get("format", "mp3")).lower()
            out_file = str((out_dir / f"step_{idx}.{fmt}").resolve())
            res = export_audio_file(src, out_file, fmt=fmt)
            artifacts.append({"step": idx, "op": op, "out_path": res})

    return {"name": recipe.get("name", "Untitled Workflow"), "artifacts": artifacts, "final_wav": last_wav}
