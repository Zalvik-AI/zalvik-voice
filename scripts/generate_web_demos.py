#!/usr/bin/env python3
"""Generate authentic offline AI audio showcase demos + metadata for web/public/demos/."""
from __future__ import annotations

import json
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BACKEND_DIR = ROOT / "backend"
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from audio_fx import apply_studio_fx, export_audio_file
from hinglish_ssml import parse_ssml_to_engine_text
from tts_kitten import KittenTTSEngine
from tts_mlx import OmniVoiceMLXEngine


def main() -> int:
    demos_dir = ROOT / "web" / "public" / "demos"
    demos_dir.mkdir(parents=True, exist_ok=True)

    catalog: list[dict] = []

    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)

        # 1. KittenTTS Mini (Apache-2.0 CPU ONNX)
        kitten = KittenTTSEngine()
        kitten.load()
        t0 = time.perf_counter()
        raw_k = str(tmp / "kitten_raw.wav")
        fx_k = str(tmp / "kitten_fx.wav")
        k_script = "Welcome to Zalvik Voice. Fast, private speech synthesis running locally on your computer with zero cloud uploads."
        k_res = kitten.synthesize(text=k_script, output_wav_path=raw_k, voice="Jasper", speed=1.0)
        apply_studio_fx(raw_k, fx_k, preset="broadcast_warm")
        k_mp3 = demos_dir / "en-kitten-studio.mp3"
        export_audio_file(fx_k, str(k_mp3), fmt="mp3", bitrate="192k")
        catalog.append({
            "id": "en-kitten-studio",
            "title": "English Studio Narration",
            "category": "English",
            "model": "KittenTTS Mini 0.8 (Jasper)",
            "runtime": "ONNX Runtime (CPU)",
            "license": "Apache-2.0",
            "audio_url": "/demos/en-kitten-studio.mp3",
            "duration_s": round(float(k_res["duration_s"]), 2),
            "synthesis_s": round(time.perf_counter() - t0, 2),
            "script": k_script,
            "disclosure": "AI-synthesized locally by Zalvik Voice (KittenTTS Mini 0.8, Apache-2.0).",
        })
        kitten.unload()

        # 2-5. OmniVoice 0.6B (Apple Silicon MLX bfloat16 Voice Design)
        omni = OmniVoiceMLXEngine(precision="bfloat16")
        omni.load()

        specs = [
            {
                "id": "en-omnivoice-design",
                "title": "Expressive Voice Design",
                "category": "English",
                "instruct": "female, young adult, warm storytelling clarity, moderate pitch",
                "language": "en",
                "script": "<speak>Your voice belongs on your own machine.<break time=\"350ms\"/> Zalvik Voice gives creators unlimited local generation, stems, and dubbing.</speak>",
                "fx": "broadcast_warm",
            },
            {
                "id": "hi-devanagari-natural",
                "title": "Hindi Devanagari Narration",
                "category": "Hindi",
                "instruct": "male, calm natural pitch, clear studio diction",
                "language": "hi",
                "script": "नमस्ते! ज़ाल्विक वॉइस आपके मैक और लोकल सर्वर पर पूरी तरह ऑफ़लाइन चलता है। आपकी आवाज़, आपका नियंत्रण।",
                "fx": "studio_clean",
            },
            {
                "id": "hinglish-codeswitch",
                "title": "Hinglish Code-Switched Creator",
                "category": "Hinglish",
                "instruct": "male, friendly, clear energetic tone, moderate pitch",
                "language": "None",
                "script": "Namaste creators! ज़ाल्विक वॉइस में अब English और हिंदी दोनों एक साथ बिल्कुल natural sound करते हैं।",
                "fx": "podcast_presence",
            },
            {
                "id": "ssml-prosody-showcase",
                "title": "SSML Break & Acronym Normalization",
                "category": "Expressive",
                "instruct": "female, crisp broadcast narrator, moderate pitch",
                "language": "en",
                "script": "<speak>Local AI workloads use <say-as interpret-as=\"spell-out\">GPU</say-as> acceleration.<break time=\"400ms\"/> Status code <say-as interpret-as=\"digits\">200</say-as> ready offline.</speak>",
                "fx": "broadcast_warm",
            },
        ]

        for sp in specs:
            parsed = parse_ssml_to_engine_text(sp["script"])
            t1 = time.perf_counter()
            raw_wav = str(tmp / f"{sp['id']}_raw.wav")
            fx_wav = str(tmp / f"{sp['id']}_fx.wav")
            res = omni.synthesize(
                text=parsed["text"],
                output_wav_path=raw_wav,
                language=sp["language"],
                instruct=sp["instruct"],
                num_steps=20,
                speed=float(parsed["speed_multiplier"]),
            )
            apply_studio_fx(raw_wav, fx_wav, preset=sp["fx"])
            out_mp3 = demos_dir / f"{sp['id']}.mp3"
            export_audio_file(fx_wav, str(out_mp3), fmt="mp3", bitrate="192k")
            catalog.append({
                "id": sp["id"],
                "title": sp["title"],
                "category": sp["category"],
                "model": "OmniVoice 0.6B (Voice Design)",
                "runtime": "Apple MLX bfloat16",
                "license": "Apache-2.0 code / CC-BY-NC weights",
                "audio_url": f"/demos/{sp['id']}.mp3",
                "duration_s": round(float(res["duration_s"]), 2),
                "synthesis_s": round(time.perf_counter() - t1, 2),
                "script": sp["script"],
                "resolved_script": parsed["text"],
                "disclosure": "AI-synthesized locally by Zalvik Voice (OmniVoice 0.6B Voice Design).",
            })
        omni.unload()

    (demos_dir / "demos.json").write_text(json.dumps(catalog, indent=2), encoding="utf-8")
    print(f"Generated {len(catalog)} offline audio showcase clips in {demos_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
