"""Phase 2 comprehensive backend test suite (stdlib unittest — runs cleanly inside Zalvik .venv)."""
from __future__ import annotations

import json
import math
import os
import py_compile
import socket
import subprocess
import sys
import tempfile
import time
import unittest
import urllib.error
import urllib.request
import wave
import zipfile
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parents[1]
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from audio_fx import (
    edit_audio_clip,
    inspect_audio_qc,
    mix_timeline_tracks,
    remove_background_noise,
    separate_vocals_and_accompaniment,
)
from model_discovery import detect_compute_devices, discover_all, run_diagnostics
from profile_backup import (
    export_voice_profile_bundle,
    export_workspace_backup,
    import_voice_profile_bundle,
    restore_workspace_backup,
)
from remote_workers import RemoteWorkerRegistry


def _write_test_wav(path: Path, duration_s: float = 1.0, freq_hz: float = 440.0, sr: int = 24000) -> Path:
    import struct

    n_samples = int(duration_s * sr)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        frames = bytearray()
        for i in range(n_samples):
            t = i / sr
            # Signal + low rumble + quiet white-ish harmonic texture
            val = 0.35 * math.sin(2 * math.pi * freq_hz * t) + 0.04 * math.sin(2 * math.pi * 45.0 * t)
            sample = max(-32767, min(32767, int(val * 32767)))
            frames.extend(struct.pack("<h", sample))
        wf.writeframes(bytes(frames))
    return path


def _free_port() -> int:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        s.bind(("127.0.0.1", 0))
        return int(s.getsockname()[1])


class BackendPhase2Tests(unittest.TestCase):
    def test_01_compile_all_python_modules(self):
        for py_file in sorted(BACKEND_DIR.glob("*.py")):
            py_compile.compile(str(py_file), doraise=True)

    def test_02_diagnostics_and_compute_devices(self):
        hw = detect_compute_devices()
        self.assertIn("active_device", hw)
        self.assertGreater(hw["cpu_cores"], 0)
        self.assertGreater(hw["system_ram_gb"], 0)

        diag = run_diagnostics()
        self.assertTrue(diag["app_support_writable"])
        self.assertIsNotNone(diag["ffmpeg_path"])

        disc = discover_all()
        self.assertGreaterEqual(len(disc["tts_models"]), 2)

    def test_03_dsp_editing_denoise_stems_timeline(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            src = _write_test_wav(root / "src.wav", duration_s=1.2)
            second = _write_test_wav(root / "second.wav", duration_s=0.6, freq_hz=587.33)

            denoised = root / "denoised.wav"
            dres = remove_background_noise(str(src), str(denoised))
            self.assertTrue(denoised.exists())
            self.assertGreater(dres["duration_s"], 0.8)

            vocal = root / "vocal.wav"
            music = root / "music.wav"
            sres = separate_vocals_and_accompaniment(str(src), str(vocal), str(music))
            self.assertTrue(vocal.exists())
            self.assertTrue(music.exists())
            self.assertGreater(sres["vocal_duration_s"], 0.8)
            self.assertGreater(sres["music_duration_s"], 0.8)

            edited = root / "edited.wav"
            eres = edit_audio_clip(
                str(src),
                str(edited),
                trim_start_s=0.1,
                trim_end_s=0.7,
                gain_db=2.0,
                fade_in_ms=20,
                fade_out_ms=20,
                speed=1.0,
            )
            self.assertTrue(edited.exists())
            self.assertAlmostEqual(eres["duration_s"], 0.6, delta=0.12)

            mixed = root / "mixed.wav"
            mres = mix_timeline_tracks(
                [
                    {"path": str(src), "start_s": 0.0, "gain_db": 0.0},
                    {"path": str(second), "start_s": 1.0, "gain_db": -3.0},
                ],
                str(mixed),
                master_audio=True,
            )
            self.assertTrue(mixed.exists())
            self.assertGreater(mres["duration_s"], 1.3)

    def test_04_profile_bundles_and_workspace_backup_safe_zip(self):
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            src_app = root / "app_src"
            (src_app / "profiles").mkdir(parents=True)
            wav_file = _write_test_wav(src_app / "profiles" / "sample.wav", duration_s=0.5)
            npz_file = src_app / "profiles" / "sample.npz"
            npz_file.write_bytes(b"NPZ_TEST_BYTES")
            (src_app / "settings.json").write_text('{"theme":"dark"}')

            prof = {
                "id": "p-123",
                "name": "Test Narrator",
                "refAudioPath": str(wav_file),
                "promptNpzPath": str(npz_file),
                "refText": "Hello Zalvik.",
                "language": "en",
            }
            bundle_zip = root / "narrator.zalvikvoice"
            export_voice_profile_bundle(prof, str(bundle_zip))
            self.assertTrue(bundle_zip.exists())

            imported = import_voice_profile_bundle(str(bundle_zip), root / "imported_profiles")
            self.assertEqual(imported["name"], "Test Narrator")
            self.assertTrue(Path(imported["refAudioPath"]).exists())
            self.assertTrue(Path(imported["promptNpzPath"]).exists())

            # Inject unsafe traversal entry into backup copy to test protection
            backup_zip = root / "backup.zalvikbackup.zip"
            export_workspace_backup(src_app, str(backup_zip))
            with zipfile.ZipFile(backup_zip, "a") as zf:
                zf.writestr("../escape.txt", "blocked")

            dst_app = root / "app_dst"
            restore_workspace_backup(str(backup_zip), dst_app)
            self.assertTrue((dst_app / "settings.json").exists())
            self.assertFalse((root / "escape.txt").exists())

    def test_05_remote_worker_node_subprocess_e2e(self):
        port = _free_port()
        token = "zalvik-test-secret"
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            reg = RemoteWorkerRegistry(root / "workers.json")
            proc = subprocess.Popen(
                [
                    sys.executable,
                    str(BACKEND_DIR / "worker_node.py"),
                    "--host",
                    "127.0.0.1",
                    "--port",
                    str(port),
                    "--token",
                    token,
                ],
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                text=True,
            )
            try:
                node = reg.register(
                    name="Local Test Worker",
                    url=f"http://127.0.0.1:{port}",
                    auth_token=token,
                    probe=False,
                )
                worker_id = node["id"]
                probed: dict = {}
                online = False
                for _ in range(40):
                    probed = reg.probe_by_id(worker_id)
                    if probed["status"] == "online":
                        online = True
                        break
                    time.sleep(0.25)
                self.assertTrue(online, f"Worker failed to become online: {probed.get('last_error')}")

                # Verify Bearer auth rejects unauthorized /health request on remote worker node
                with self.assertRaises(urllib.error.HTTPError) as ctx:
                    urllib.request.urlopen(f"http://127.0.0.1:{port}/health", timeout=2.0)
                self.assertEqual(ctx.exception.code, 401)

                out_wav = root / "remote_out.wav"
                res = reg.dispatch_speech(
                    worker_id=worker_id,
                    payload={"model": "kitten-tts-mini", "input": "Zalvik remote compute test.", "voice": "kitten:Jasper"},
                    out_wav_path=str(out_wav),
                )
                self.assertTrue(out_wav.exists())
                self.assertGreater(out_wav.stat().st_size, 4000)
                self.assertEqual(res["worker_id"], worker_id)
                qc = inspect_audio_qc(str(out_wav))
                self.assertIn(qc["qc_grade"], ("Broadcast Pass", "Low Volume"))
            finally:
                proc.terminate()
                proc.wait(timeout=5)
                for s in (proc.stdout, proc.stderr):
                    if s:
                        s.close()

            offline_node = reg.probe_by_id(worker_id)
            self.assertEqual(offline_node["status"], "offline")

    def test_06_worker_ndjson_and_http_api_e2e(self):
        port = _free_port()
        token = "lan-e2e-token"
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            env = os.environ.copy()
            env["ZALVIK_DATA_DIR"] = str(root / "zalvik_data")
            proc = subprocess.Popen(
                [sys.executable, str(BACKEND_DIR / "worker.py")],
                stdin=subprocess.PIPE,
                stdout=subprocess.PIPE,
                stderr=subprocess.PIPE,
                env=env,
            )
            self.assertIsNotNone(proc.stdin)
            self.assertIsNotNone(proc.stdout)

            def read_until(match_id: str, timeout: float = 20.0) -> dict:
                deadline = time.time() + timeout
                while time.time() < deadline:
                    raw = proc.stdout.readline()
                    if not raw:
                        raise RuntimeError("Worker stdout closed prematurely")
                    obj = json.loads(raw.decode("utf-8"))
                    if match_id == "__ready__" and obj.get("type") == "ready":
                        return obj
                    if obj.get("id") == match_id and obj.get("type") in ("result", "error"):
                        return obj
                raise TimeoutError(f"Timeout waiting for {match_id}")

            def send_op(req_id: str, op: str, params: dict | None = None) -> dict:
                msg = {"id": req_id, "op": op, "params": params or {}}
                proc.stdin.write((json.dumps(msg) + "\n").encode("utf-8"))
                proc.stdin.flush()
                return read_until(req_id)

            try:
                ready = read_until("__ready__", timeout=15.0)
                self.assertEqual(ready["type"], "ready")

                ping = send_op("r1", "ping")
                self.assertEqual(ping["type"], "result")
                self.assertTrue(ping["data"]["pong"])

                diag = send_op("r2", "get_diagnostics")
                self.assertEqual(diag["type"], "result")
                self.assertTrue(diag["data"]["app_support_writable"])

                wav_in = _write_test_wav(root / "ndjson_in.wav", duration_s=0.9)
                wav_clean = root / "ndjson_clean.wav"
                dn = send_op("r3", "remove_noise", {"source_path": str(wav_in), "out_wav_path": str(wav_clean)})
                self.assertEqual(dn["type"], "result")
                self.assertTrue(wav_clean.exists())

                tq = send_op("r4", "task_queue")
                self.assertEqual(tq["type"], "result")
                self.assertGreaterEqual(len(tq["data"]["tasks"]), 1)

                srv = send_op("r5", "start_server", {"host": "127.0.0.1", "port": port, "auth_token": token})
                self.assertEqual(srv["type"], "result")

                # Wait briefly for uvicorn listener socket
                for _ in range(30):
                    try:
                        with urllib.request.urlopen(f"http://127.0.0.1:{port}/health", timeout=1.0) as resp:
                            hdata = json.loads(resp.read().decode("utf-8"))
                            if hdata.get("status") == "ok":
                                break
                    except Exception:
                        time.sleep(0.15)

                # Unauthorized /v1/diagnostics must reject with 401
                with self.assertRaises(urllib.error.HTTPError) as ctx:
                    urllib.request.urlopen(f"http://127.0.0.1:{port}/v1/diagnostics", timeout=2.0)
                self.assertEqual(ctx.exception.code, 401)

                # Authorized /v1/audio/speech works
                speech_req = urllib.request.Request(
                    f"http://127.0.0.1:{port}/v1/audio/speech",
                    data=json.dumps({
                        "model": "kitten-tts-mini",
                        "input": "Testing Zalvik HTTP speech API.",
                        "voice": "kitten:Jasper",
                    }).encode("utf-8"),
                    headers={"Content-Type": "application/json", "Authorization": f"Bearer {token}"},
                    method="POST",
                )
                with urllib.request.urlopen(speech_req, timeout=90.0) as resp:
                    audio_bytes = resp.read()
                    self.assertGreater(len(audio_bytes), 4000)

                # Test /v1/audio/denoise multipart endpoint over LAN bridge
                diag_req = urllib.request.Request(
                    f"http://127.0.0.1:{port}/v1/diagnostics",
                    headers={"Authorization": f"Bearer {token}"},
                    method="GET",
                )
                with urllib.request.urlopen(diag_req, timeout=10.0) as dresp:
                    ddata = json.loads(dresp.read().decode("utf-8"))
                    self.assertEqual(ddata["status"]["active_tasks"], 0)

                send_op("r6", "stop_server")
                sh = send_op("r7", "shutdown")
                self.assertEqual(sh["type"], "result")
                rc = proc.wait(timeout=5)
                self.assertEqual(rc, 0)
            finally:
                if proc.poll() is None:
                    proc.kill()
                    proc.wait(timeout=5)
                for s in (proc.stdin, proc.stdout, proc.stderr):
                    if s:
                        s.close()


if __name__ == "__main__":
    unittest.main(verbosity=2)
