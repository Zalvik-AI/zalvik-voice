#!/usr/bin/env python3
"""Cross-platform Windows/Linux Desktop + System Tray companion for Zalvik Voice (AGPL-3.0)."""
from __future__ import annotations

import argparse
import os
import sys
import threading
import time
import webbrowser
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parents[1]
BACKEND_DIR = ROOT_DIR / "backend"
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))


def run_desktop_companion(host: str = "127.0.0.1", port: int = 8765, open_browser: bool = True, use_tray: bool = True) -> int:
    from model_discovery import detect_compute_devices
    from tts_kitten import KittenTTSEngine
    from tts_mlx import OmniVoiceMLXEngine
    from http_server import LocalHttpServer
    from remote_workers import RemoteWorkerRegistry
    from worker import default_app_support_dir

    data_dir = default_app_support_dir()
    data_dir.mkdir(parents=True, exist_ok=True)

    class CompanionBridge:
        def __init__(self) -> None:
            self.synth_api_lock = threading.Lock()
            self.engine = OmniVoiceMLXEngine(precision="bfloat16")
            self.kitten = KittenTTSEngine()
            self.remote_workers = RemoteWorkerRegistry(data_dir / "remote_workers.json")

        def _status_payload(self) -> dict:
            hw = detect_compute_devices()
            return {"tts_loaded": self.engine.is_loaded, "kitten_loaded": self.kitten.is_loaded, "hardware": hw}

        def _list_tasks(self) -> list:
            return []

    bridge = CompanionBridge()
    srv = LocalHttpServer(bridge, data_dir=data_dir)
    info = srv.start(host=host, port=port)
    url = info["local_url"]
    print(f"Zalvik Voice Workstation serving at {url} ({detect_compute_devices().get('active_device')})")

    if open_browser:
        webbrowser.open(url)

    tray_icon = None
    if use_tray:
        try:
            import pystray
            from PIL import Image

            icon_path = ROOT_DIR / "assets" / "branding" / "png" / "zalvik-mark-dark-128.png"
            img = Image.open(icon_path) if icon_path.exists() else Image.new("RGB", (64, 64), (11, 17, 32))

            def on_open(_icon, _item):
                webbrowser.open(url)

            def on_quit(icon, _item):
                srv.stop()
                icon.stop()

            menu = pystray.Menu(
                pystray.MenuItem("Open Zalvik Voice UI", on_open, default=True),
                pystray.MenuItem("Quit Zalvik Voice", on_quit),
            )
            tray_icon = pystray.Icon("zalvik-voice", img, "Zalvik Voice", menu)
            tray_icon.run()
            return 0
        except Exception:
            pass

    try:
        while True:
            time.sleep(1.0)
    except KeyboardInterrupt:
        srv.stop()
    return 0


if __name__ == "__main__":
    p = argparse.ArgumentParser(description="Zalvik Voice Cross-Platform Desktop Companion")
    p.add_argument("--host", default="127.0.0.1")
    p.add_argument("--port", type=int, default=8765)
    p.add_argument("--no-browser", action="store_true")
    p.add_argument("--no-tray", action="store_true")
    args = p.parse_args()
    raise SystemExit(run_desktop_companion(args.host, args.port, not args.no_browser, not args.no_tray))
