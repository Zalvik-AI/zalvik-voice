"""Verification tests for model adapters, Hinglish/SSML, document importer, workflows, reference QC, HTTP endpoints, Python SDK, and CLI."""
from __future__ import annotations

import os
import subprocess
import sys
import tempfile
import time
import unittest
import wave
import zipfile
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
BACKEND_DIR = ROOT / "backend"
SDK_PY_DIR = ROOT / "packages" / "sdk" / "python"
for p in (str(BACKEND_DIR), str(SDK_PY_DIR)):
    if p not in sys.path:
        sys.path.insert(0, p)

from audio_fx import score_reference_quality
from document_importer import extract_chapters_from_document
from hinglish_ssml import detect_script_mix, parse_ssml_to_engine_text, resolve_synthesis_language
from http_server import LocalHttpServer
from model_adapters import AdapterRegistry, check_safe_model_files
from tts_kitten import KittenTTSEngine
from workflows import execute_safe_recipe, validate_workflow_recipe
from zalvik_voice import ZalvikApiError, ZalvikClient


def _write_test_wav(path: Path, freq_hz: float = 220.0, duration_s: float = 4.0, amp: float = 0.25) -> None:
    sr = 24000
    t = np.linspace(0.0, duration_s, int(sr * duration_s), endpoint=False)
    sig = amp * np.sin(2.0 * np.pi * freq_hz * t)
    # Realistic speech pauses (~25% low-noise floor across start & mid-pause) for percentile SNR measurement
    sig[: int(0.6 * sr)] = 0.0005 * np.sin(2.0 * np.pi * 60.0 * t[: int(0.6 * sr)])
    sig[int(2.0 * sr) : int(2.5 * sr)] = 0.0005 * np.sin(2.0 * np.pi * 60.0 * t[int(2.0 * sr) : int(2.5 * sr)])
    pcm = np.clip(sig * 32767.0, -32767, 32767).astype(np.int16)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes(pcm.tobytes())


class DummyEngine:
    is_loaded = False

    def unload(self) -> None:
        self.is_loaded = False


class DummyWorker:
    def __init__(self) -> None:
        self.engine = DummyEngine()
        self.kitten = KittenTTSEngine()
        self.device_info = {"active_device": "test", "system_ram_gb": 16.0}
        self._tasks: list[dict] = []

    def _list_tasks(self) -> list[dict]:
        return self._tasks

    def _run_transcribe_sync(self, params: dict) -> dict:
        return {"text": "test transcription", "model": params.get("model_id", "sherpa-parakeet-v3")}


class TestEcosystemModules(unittest.TestCase):
    def test_adapter_registry_and_safety_audit(self) -> None:
        reg = AdapterRegistry()
        catalog = reg.list_catalog()
        ids = {c["model_id"]: c for c in catalog}
        self.assertIn("omnivoice-mlx", ids)
        self.assertIn("kitten-tts-mini", ids)
        self.assertIn("zalvik-future-slot", ids)
        self.assertEqual(ids["zalvik-future-slot"]["status"], "future_slot")
        self.assertTrue(ids["kitten-tts-mini"]["commercial_ok"])
        self.assertFalse(ids["omnivoice-mlx"]["commercial_ok"])

        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            (d / "weights.safetensors").write_bytes(b"ok")
            (d / "config.json").write_text("{}", encoding="utf-8")
            clean_rep = check_safe_model_files(d)
            self.assertTrue(clean_rep["passes_safety_audit"])
            self.assertEqual(clean_rep["safe_file_count"], 2)

            (d / "legacy.pkl").write_bytes(b"unsafe")
            dirty_rep = check_safe_model_files(d)
            self.assertFalse(dirty_rep["passes_safety_audit"])
            self.assertIn("legacy.pkl", dirty_rep["unsafe_pickle_files"])

    def test_hinglish_and_ssml_parsing(self) -> None:
        en_det = detect_script_mix("Welcome to local speech synthesis on workstation hardware.")
        self.assertEqual(en_det["detected"], "en")

        hi_det = detect_script_mix("नमस्ते दुनिया, यह एक स्थानीय परीक्षण है।")
        self.assertEqual(hi_det["detected"], "hi")

        hinglish_det = detect_script_mix("Bhai yeh feature bilkul mast hai, चलो test करते हैं!")
        self.assertEqual(hinglish_det["detected"], "hinglish")

        roman_hinglish = detect_script_mix("Arre bhai yeh kya hai, bahut acha kaam karo!")
        self.assertEqual(roman_hinglish["detected"], "hinglish")
        self.assertEqual(resolve_synthesis_language("hinglish", roman_hinglish), "hi")
        self.assertEqual(resolve_synthesis_language("hinglish", hinglish_det), "None")
        self.assertEqual(resolve_synthesis_language("English", en_det), "English")

        ssml = (
            '<speak><prosody rate="fast">Namaste dost!</prosody>'
            '<break time="500ms"/>Your OTP is <say-as interpret-as="digits">409</say-as>. '
            '<say-as interpret-as="spell-out">ZV</say-as> Rs. 500</speak>'
        )
        parsed = parse_ssml_to_engine_text(ssml)
        self.assertTrue(parsed["ssml_parsed"])
        self.assertAlmostEqual(parsed["speed_multiplier"], 1.15, places=2)
        self.assertIn("[pause 500ms]", parsed["text"])
        self.assertIn("four zero nine", parsed["text"])
        self.assertIn("Z V", parsed["text"])
        self.assertIn("500 rupees", parsed["text"])

    def test_document_importer_txt_md_docx_epub(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            root = Path(td)

            md = root / "book.md"
            md.write_text("# Chapter One\nFirst paragraph.\n\n# Chapter Two\nSecond paragraph.", encoding="utf-8")
            md_chaps = extract_chapters_from_document(str(md))
            self.assertEqual(len(md_chaps), 2)
            self.assertEqual(md_chaps[0]["title"], "Chapter One")
            self.assertEqual(md_chaps[1]["text"], "Second paragraph.")

            docx = root / "sample.docx"
            doc_xml = (
                '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
                '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
                "<w:body><w:p><w:r><w:t>Hello from DOCX chapter one.</w:t></w:r></w:p>"
                "<w:p><w:r><w:t>Second DOCX paragraph.</w:t></w:r></w:p></w:body></w:document>"
            )
            with zipfile.ZipFile(docx, "w") as zf:
                zf.writestr("word/document.xml", doc_xml)
            docx_chaps = extract_chapters_from_document(str(docx))
            self.assertEqual(len(docx_chaps), 1)
            self.assertIn("Hello from DOCX", docx_chaps[0]["text"])

            epub = root / "sample.epub"
            xhtml = (
                '<?xml version="1.0" encoding="utf-8"?>'
                "<html><head><title>Prologue</title></head>"
                "<body><h1>Prologue</h1><p>Zalvik Voice reads EPUB files offline cleanly.</p></body></html>"
            )
            with zipfile.ZipFile(epub, "w") as zf:
                zf.writestr("OEBPS/chap1.xhtml", xhtml)
            epub_chaps = extract_chapters_from_document(str(epub))
            self.assertEqual(len(epub_chaps), 1)
            self.assertEqual(epub_chaps[0]["title"], "Prologue")
            self.assertIn("EPUB files offline", epub_chaps[0]["text"])

    def test_workflow_validation_and_safe_execution(self) -> None:
        with self.assertRaises(PermissionError):
            validate_workflow_recipe({"name": "Bad", "steps": [{"op": "shell_exec", "cmd": "rm -rf /"}]})

        with tempfile.TemporaryDirectory() as td:
            root = Path(td)
            recipe = {
                "name": "Clean & Export Pipeline",
                "steps": [
                    {"op": "tts", "text": "Testing declarative audio pipeline.", "voice": "kitten:Jasper"},
                    {"op": "denoise", "noise_floor_db": -28.0},
                    {"op": "fx", "preset": "studio_clean"},
                    {"op": "export", "format": "mp3"},
                ],
            }
            worker = DummyWorker()
            res = execute_safe_recipe(recipe, root / "out", worker_server=worker)
            self.assertEqual(len(res["artifacts"]), 4)
            self.assertTrue(Path(res["final_wav"]).exists())
            self.assertTrue(Path(res["artifacts"][-1]["out_path"]).exists())

    def test_reference_quality_scorer(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            clean_wav = Path(td) / "clean.wav"
            _write_test_wav(clean_wav, duration_s=5.0, amp=0.25)
            rep_clean = score_reference_quality(str(clean_wav))
            self.assertGreaterEqual(rep_clean["quality_score"], 80)
            self.assertEqual(rep_clean["grade"], "Studio Reference")

            clipped_wav = Path(td) / "clipped.wav"
            _write_test_wav(clipped_wav, duration_s=5.0, amp=1.5)
            rep_clip = score_reference_quality(str(clipped_wav))
            self.assertEqual(rep_clip["grade"], "Clipping Detected")
            self.assertGreater(rep_clip["clipping_ratio"], 0.01)

    def test_http_endpoints_sdk_cli_and_rate_limit(self) -> None:
        old_rpm = os.environ.get("ZALVIK_RATE_LIMIT_RPM")
        os.environ["ZALVIK_RATE_LIMIT_RPM"] = "12"
        with tempfile.TemporaryDirectory() as td:
            tmp = Path(td)
            worker = DummyWorker()
            srv = LocalHttpServer(worker, data_dir=tmp)
            port = 18799
            srv.start(host="127.0.0.1", port=port, auth_token="zalvik-test-secret")
            try:
                client = ZalvikClient(base_url=f"http://127.0.0.1:{port}", api_key="zalvik-test-secret", timeout=90.0)
                health = None
                for _ in range(50):
                    try:
                        health = client.health()
                        break
                    except Exception:
                        time.sleep(0.1)
                self.assertIsNotNone(health, "HTTP server did not become ready within 5 seconds")
                self.assertEqual(health["status"], "ok")
                self.assertTrue(health["auth_required"])

                models = client.models()
                self.assertTrue(any("id" in m for m in models))

                voices = client.voices()
                self.assertTrue(any(v["id"] == "kitten:Jasper" for v in voices))

                # Adapter catalog endpoint + quality upload + doc upload
                import urllib.request
                req = urllib.request.Request(
                    f"http://127.0.0.1:{port}/v1/adapters",
                    headers={"Authorization": "Bearer zalvik-test-secret"},
                )
                with urllib.request.urlopen(req, timeout=15) as r:
                    self.assertEqual(r.headers.get("X-Content-Type-Options"), "nosniff")
                    self.assertIn(b"zalvik-future-slot", r.read())

                wav_in = tmp / "in.wav"
                _write_test_wav(wav_in)
                q_raw = client._upload_multipart("/v1/audio/quality", wav_in)
                self.assertIn(b"quality_score", q_raw)

                md_in = tmp / "sample.md"
                md_in.write_text("# First\nBody text here.", encoding="utf-8")
                doc_raw = client._upload_multipart("/v1/documents/extract", md_in)
                self.assertIn(b"First", doc_raw)

                # Unauthorized request blocked
                bad_client = ZalvikClient(base_url=f"http://127.0.0.1:{port}", api_key="wrong", timeout=15.0)
                with self.assertRaises(ZalvikApiError) as ctx:
                    bad_client.models()
                self.assertEqual(ctx.exception.status_code, 401)

                # CLI help and live health query
                cli_path = ROOT / "scripts" / "zalvik_cli.py"
                proc_help = subprocess.run([sys.executable, str(cli_path), "--help"], capture_output=True, text=True)
                self.assertEqual(proc_help.returncode, 0)
                proc_health = subprocess.run(
                    [sys.executable, str(cli_path), "--url", f"http://127.0.0.1:{port}", "--token", "zalvik-test-secret", "health"],
                    capture_output=True,
                    text=True,
                )
                self.assertEqual(proc_health.returncode, 0)
                self.assertIn('"engine": "zalvik-voice"', proc_health.stdout)

                # Trigger rate limit (>12 /v1/* calls in 60s)
                hit_429 = False
                for _ in range(15):
                    try:
                        client.voices()
                    except ZalvikApiError as exc:
                        if exc.status_code == 429:
                            hit_429 = True
                            break
                self.assertTrue(hit_429, "Expected HTTP 429 rate-limit response when exceeding ZALVIK_RATE_LIMIT_RPM")
            finally:
                srv.stop()
                if old_rpm is None:
                    os.environ.pop("ZALVIK_RATE_LIMIT_RPM", None)
                else:
                    os.environ["ZALVIK_RATE_LIMIT_RPM"] = old_rpm

    def test_asr_language_routing_and_trim_qc(self) -> None:
        from asr_engine import is_parakeet_compatible_language, resolve_asr_candidates
        from audio_fx import analyze_audio_characteristics
        from model_discovery import DiscoveredModel

        fake_models = {
            "sherpa-parakeet-v3": DiscoveredModel(
                id="sherpa-parakeet-v3", repo_id="r1", name="Parakeet", role="asr", engine="sherpa-onnx",
                snapshot_path="/tmp", extra_path=None, size_mb=1.0, expected_size_mb=1.0, ready=True,
                commercial_ok=True, license="MIT", notes="",
            ),
            "sherpa-whisper-tiny": DiscoveredModel(
                id="sherpa-whisper-tiny", repo_id="r2", name="WhisperTiny", role="asr", engine="sherpa-onnx",
                snapshot_path="/tmp", extra_path=None, size_mb=1.0, expected_size_mb=1.0, ready=True,
                commercial_ok=True, license="MIT", notes="",
            ),
            "faster-whisper-large-v3": DiscoveredModel(
                id="faster-whisper-large-v3", repo_id="r3", name="WhisperLarge", role="asr", engine="faster-whisper",
                snapshot_path="/tmp", extra_path=None, size_mb=1.0, expected_size_mb=1.0, ready=True,
                commercial_ok=True, license="MIT", notes="",
            ),
        }
        self.assertTrue(is_parakeet_compatible_language("English"))
        self.assertFalse(is_parakeet_compatible_language("Hinglish"))
        self.assertFalse(is_parakeet_compatible_language("Hindi"))

        en_cands = [m.id for m in resolve_asr_candidates("sherpa-parakeet-v3", "English", models=fake_models)]
        self.assertEqual(en_cands[0], "sherpa-parakeet-v3")
        self.assertIn("faster-whisper-large-v3", en_cands)

        hi_cands = [m.id for m in resolve_asr_candidates("sherpa-parakeet-v3", "Hinglish", models=fake_models)]
        self.assertEqual(hi_cands[0], "faster-whisper-large-v3")
        self.assertEqual(hi_cands[-1], "sherpa-parakeet-v3")

        with tempfile.TemporaryDirectory() as td:
            wav_long = Path(td) / "long.wav"
            _write_test_wav(wav_long, duration_s=10.0)
            rep_trim = score_reference_quality(str(wav_long), start_s=2.0, end_s=7.0)
            self.assertGreaterEqual(rep_trim["duration_s"], 4.8)
            self.assertLessEqual(rep_trim["duration_s"], 5.2)
            ana_trim = analyze_audio_characteristics(str(wav_long), start_s=2.0, end_s=7.0)
            self.assertGreaterEqual(ana_trim["duration_s"], 4.8)
            self.assertLessEqual(ana_trim["duration_s"], 5.2)


if __name__ == "__main__":
    unittest.main()
