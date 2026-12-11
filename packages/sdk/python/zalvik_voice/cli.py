"""Console entrypoint for the zero-dependency zalvik-voice Python SDK package."""
from __future__ import annotations

import argparse
import json
import sys
from typing import Optional

from .client import ZalvikClient


def main(argv: Optional[list[str]] = None) -> int:
    p = argparse.ArgumentParser(prog="zalvik-voice-cli", description="Zalvik Voice Workstation SDK CLI")
    p.add_argument("--url", default="http://127.0.0.1:8765", help="Server base URL")
    p.add_argument("--token", default="", help="Optional Bearer auth token")

    sub = p.add_subparsers(dest="cmd", required=True)
    sub.add_parser("health", help="Probe server health")
    sub.add_parser("models", help="List ready models")
    sub.add_parser("voices", help="List available voices")
    sub.add_parser("devices", help="Show compute backend hardware")

    sp = sub.add_parser("speak", help="Synthesize speech to WAV/MP3")
    sp.add_argument("text", help="Text to speak")
    sp.add_argument("-v", "--voice", default="kitten:Jasper")
    sp.add_argument("-o", "--out", required=True)
    sp.add_argument("--format", default="wav", choices=["wav", "mp3", "m4a", "flac"])
    sp.add_argument("--speed", type=float, default=1.0)
    sp.add_argument("--fx", default="studio_clean")

    tr = sub.add_parser("transcribe", help="Transcribe local audio/video file")
    tr.add_argument("file", help="Audio or video file path")
    tr.add_argument("--model", default="sherpa-parakeet-v3")

    dn = sub.add_parser("denoise", help="Remove background noise from audio")
    dn.add_argument("file", help="Input audio file")
    dn.add_argument("-o", "--out", required=True)
    dn.add_argument("--floor", type=float, default=-26.0)

    args = p.parse_args(argv)
    client = ZalvikClient(base_url=args.url, api_key=args.token or None)

    if args.cmd == "health":
        print(json.dumps(client.health(), indent=2))
    elif args.cmd == "models":
        print(json.dumps(client.models(), indent=2))
    elif args.cmd == "voices":
        print(json.dumps(client.voices(), indent=2))
    elif args.cmd == "devices":
        print(json.dumps(client.devices(), indent=2))
    elif args.cmd == "speak":
        client.speak(
            args.text,
            voice=args.voice,
            speed=args.speed,
            fx_preset=args.fx,
            response_format=args.format,
            out_path=args.out,
        )
        print(f"Wrote audio to {args.out}")
    elif args.cmd == "transcribe":
        print(json.dumps(client.transcribe(args.file, model=args.model), indent=2))
    elif args.cmd == "denoise":
        client.denoise(args.file, noise_floor_db=args.floor, out_path=args.out)
        print(f"Wrote denoised audio to {args.out}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
