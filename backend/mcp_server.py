#!/usr/bin/env python3
"""Minimal stdio JSON-RPC MCP server bridging AI assistants to Zalvik Voice's Local API."""
from __future__ import annotations

import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

BASE_URL = os.environ.get("ZALVIK_VOICE_URL", "http://127.0.0.1:8765").rstrip("/")


def _http_json(path: str, payload: dict | None = None) -> Any:
    url = f"{BASE_URL}{path}"
    data = json.dumps(payload).encode("utf-8") if payload is not None else None
    headers = {"Content-Type": "application/json"} if payload is not None else {}
    req = urllib.request.Request(url, data=data, headers=headers, method="POST" if data else "GET")
    with urllib.request.urlopen(req, timeout=120) as resp:
        return json.loads(resp.read().decode("utf-8"))


def _http_speech(payload: dict, out_path: str) -> str:
    url = f"{BASE_URL}/v1/audio/speech"
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=180) as resp:
        raw = resp.read()
    Path(out_path).parent.mkdir(parents=True, exist_ok=True)
    Path(out_path).write_bytes(raw)
    return out_path


TOOLS = [
    {
        "name": "list_voices",
        "description": "List available cloned profiles, KittenTTS commercial presets, and Voice Design voices in Zalvik Voice.",
        "inputSchema": {"type": "object", "properties": {}, "required": []},
    },
    {
        "name": "speak_text",
        "description": "Synthesize speech locally through Zalvik Voice and save a WAV/MP3/M4A file.",
        "inputSchema": {
            "type": "object",
            "properties": {
                "text": {"type": "string", "description": "Script text to speak"},
                "voice": {"type": "string", "description": "Voice ID (e.g. kitten:Jasper, profile:<id>, design:...)", "default": "kitten:Jasper"},
                "output_path": {"type": "string", "description": "Destination audio file path"},
                "language": {"type": "string", "default": "en"},
                "speed": {"type": "number", "default": 1.0},
            },
            "required": ["text", "output_path"],
        },
    },
]


def _reply(msg_id: Any, result: dict) -> None:
    out = json.dumps({"jsonrpc": "2.0", "id": msg_id, "result": result})
    sys.stdout.write(out + "\n")
    sys.stdout.flush()


def _error(msg_id: Any, code: int, message: str) -> None:
    out = json.dumps({"jsonrpc": "2.0", "id": msg_id, "error": {"code": code, "message": message}})
    sys.stdout.write(out + "\n")
    sys.stdout.flush()


def main() -> int:
    for raw in sys.stdin:
        line = raw.strip()
        if not line:
            continue
        try:
            req = json.loads(line)
        except json.JSONDecodeError:
            continue

        msg_id = req.get("id")
        method = req.get("method")
        params = req.get("params") or {}

        if method == "initialize":
            _reply(
                msg_id,
                {
                    "protocolVersion": "2024-11-05",
                    "capabilities": {"tools": {}},
                    "serverInfo": {"name": "zalvik-voice-mcp", "version": "1.0.0"},
                },
            )
        elif method == "notifications/initialized":
            continue
        elif method == "tools/list":
            _reply(msg_id, {"tools": TOOLS})
        elif method == "tools/call":
            name = params.get("name")
            args = params.get("arguments") or {}
            try:
                if name == "list_voices":
                    res = _http_json("/v1/voices")
                    _reply(msg_id, {"content": [{"type": "text", "text": json.dumps(res, indent=2)}]})
                elif name == "speak_text":
                    out_file = _http_speech(
                        {
                            "model": "zalvik-voice",
                            "input": args["text"],
                            "voice": args.get("voice", "kitten:Jasper"),
                            "language": args.get("language", "en"),
                            "speed": float(args.get("speed", 1.0)),
                            "response_format": Path(args["output_path"]).suffix.lstrip(".") or "wav",
                        },
                        args["output_path"],
                    )
                    _reply(msg_id, {"content": [{"type": "text", "text": f"Saved audio to {out_file}"}]})
                else:
                    _error(msg_id, -32601, f"Unknown tool: {name}")
            except Exception as exc:
                _reply(msg_id, {"isError": True, "content": [{"type": "text", "text": f"Error: {exc} (Ensure Zalvik Voice Local API Server is running on {BASE_URL})"}]})
        elif msg_id is not None:
            _error(msg_id, -32601, f"Method not found: {method}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
