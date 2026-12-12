#!/usr/bin/env python3
"""Zalvik Voice NDJSON headless worker supporting OmniVoice MLX, KittenTTS, ASR, NLLB Dubbing, Studio FX, and LAN API."""
from __future__ import annotations

import json
import logging
from logging.handlers import RotatingFileHandler
import os
import resource
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import traceback
from pathlib import Path
from typing import Any, Optional

BACKEND_DIR = Path(__file__).resolve().parent
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from asr_engine import resolve_asr_candidates, transcribe_reference
from audio_fx import (
    analyze_audio_characteristics,
    apply_studio_fx,
    concat_audio_files,
    crossfade_concat,
    edit_audio_clip,
    export_audio_file,
    inspect_audio_qc,
    mix_timeline_tracks,
    mux_dubbed_audio_to_video,
    remove_background_noise,
    score_reference_quality,
    separate_vocals_and_accompaniment,
    write_wav,
)
from chunker import parse_multispeaker_script
from document_importer import extract_chapters_from_document
from hinglish_ssml import parse_ssml_to_engine_text, resolve_synthesis_language
from http_server import LocalHttpServer
from model_adapters import AdapterRegistry
from model_discovery import (
    delete_model_cache,
    detect_compute_devices,
    discover_all,
    download_model_from_hf,
    run_diagnostics,
)
from profile_backup import (
    export_voice_profile_bundle,
    export_workspace_backup,
    import_voice_profile_bundle,
    restore_workspace_backup,
)
from remote_workers import RemoteWorkerRegistry
from translate_engine import translate_text
from tts_kitten import KittenTTSEngine
from tts_mlx import CancelledError, OmniVoiceMLXEngine, load_audio_24k
from workflows import execute_safe_recipe


def default_app_support_dir() -> Path:
    """Resolve platform-native writable data directory (overridable via ZALVIK_DATA_DIR)."""
    env = os.environ.get("ZALVIK_DATA_DIR", "").strip()
    if env:
        return Path(env).expanduser()
    if sys.platform == "darwin":
        return Path.home() / "Library" / "Application Support" / "ZalvikVoice"
    if os.name == "nt":
        local = os.environ.get("LOCALAPPDATA") or str(Path.home() / "AppData" / "Local")
        return Path(local) / "ZalvikVoice"
    xdg = os.environ.get("XDG_DATA_HOME") or str(Path.home() / ".local" / "share")
    return Path(xdg) / "zalvik-voice"


def _setup_logging(log_dir: Path) -> logging.Logger:
    log_dir.mkdir(parents=True, exist_ok=True)
    log_file = log_dir / "backend.log"
    root = logging.getLogger("zalvikvoice")
    root.setLevel(logging.INFO)
    root.handlers.clear()
    fmt = logging.Formatter("%(asctime)s [%(levelname)s] %(name)s: %(message)s")
    fh = RotatingFileHandler(log_file, maxBytes=2 * 1024 * 1024, backupCount=2)
    fh.setFormatter(fmt)
    sh = logging.StreamHandler(sys.stderr)
    sh.setFormatter(fmt)
    root.addHandler(fh)
    root.addHandler(sh)
    return root


def _free_disk_gb() -> float:
    usage = shutil.disk_usage(Path.home())
    return round(usage.free / (1024 ** 3), 1)


def _current_rss_mb() -> float:
    try:
        out = subprocess.check_output(["ps", "-o", "rss=", "-p", str(os.getpid())], text=True).strip()
        return round(int(out) / 1024.0, 1)
    except Exception:
        return round(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss / (1024 * 1024), 1)


def _peak_rss_mb() -> float:
    return round(resource.getrusage(resource.RUSAGE_SELF).ru_maxrss / (1024 * 1024), 1)


def _mlx_mem_mb() -> tuple[float, float]:
    try:
        import mlx.core as mx
        return (
            round(mx.get_active_memory() / (1024 * 1024), 1),
            round(mx.get_peak_memory() / (1024 * 1024), 1),
        )
    except Exception:
        return 0.0, 0.0


class WorkerServer:
    def __init__(self, out_stream, logger: logging.Logger):
        self.out = out_stream
        self.logger = logger
        self.send_lock = threading.Lock()
        self.synth_api_lock = threading.Lock()
        self.engine = OmniVoiceMLXEngine(precision="bfloat16")
        self.kitten = KittenTTSEngine()
        self.app_support = default_app_support_dir()
        self.app_support.mkdir(parents=True, exist_ok=True)
        self.remote_workers = RemoteWorkerRegistry(self.app_support / "remote_workers.json")
        self.http_server = LocalHttpServer(self, data_dir=self.app_support)

        self.low_memory_mode = True
        self.idle_unload_s = 300
        self.last_used_ts = time.monotonic()

        self.active_job_lock = threading.Lock()
        self.active_job_id: Optional[str] = None
        self.cancel_event: Optional[threading.Event] = None
        self.stop_event = threading.Event()

        self.tasks_lock = threading.Lock()
        self.tasks: dict[str, dict[str, Any]] = {}

        threading.Thread(target=self._idle_watchdog, daemon=True).start()

    def _track_task(
        self,
        req_id: str,
        op: str,
        status: str = "running",
        progress: float = 0.0,
        message: str = "",
    ) -> None:
        if not req_id:
            return
        now = time.time()
        with self.tasks_lock:
            existing = self.tasks.get(req_id)
            if existing is None:
                self.tasks[req_id] = {
                    "id": req_id,
                    "op": op,
                    "status": status,
                    "progress": progress,
                    "message": message,
                    "started_at": now,
                    "updated_at": now,
                }
            else:
                existing["status"] = status
                existing["progress"] = progress
                if message:
                    existing["message"] = message
                existing["updated_at"] = now
            if len(self.tasks) > 50:
                ordered = sorted(self.tasks.values(), key=lambda t: t["updated_at"], reverse=True)[:40]
                self.tasks = {t["id"]: t for t in ordered}

    def _list_tasks(self) -> list[dict[str, Any]]:
        with self.tasks_lock:
            return sorted(self.tasks.values(), key=lambda t: t["started_at"], reverse=True)

    def send(self, obj: dict[str, Any]) -> None:
        req_id = str(obj.get("id", ""))
        msg_type = obj.get("type")
        if req_id and req_id in self.tasks:
            if msg_type == "progress":
                self._track_task(
                    req_id,
                    self.tasks[req_id]["op"],
                    status="running",
                    progress=float(obj.get("percent", 0.0)),
                    message=str(obj.get("message", "")),
                )
            elif msg_type == "result":
                self._track_task(req_id, self.tasks[req_id]["op"], status="completed", progress=100.0, message="Completed")
            elif msg_type == "error":
                status = "cancelled" if obj.get("cancelled") else "failed"
                self._track_task(req_id, self.tasks[req_id]["op"], status=status, progress=0.0, message=str(obj.get("message", "Error")))

        line = json.dumps(obj, separators=(",", ":")) + "\n"
        with self.send_lock:
            try:
                self.out.write(line.encode("utf-8"))
                self.out.flush()
            except (BrokenPipeError, OSError, ValueError):
                pass

    def _status_payload(self) -> dict[str, Any]:
        active_mb, peak_mb = _mlx_mem_mb()
        return {
            "tts_loaded": self.engine.is_loaded,
            "kitten_loaded": self.kitten.is_loaded,
            "precision": self.engine.precision,
            "model_dir": self.engine.model_dir,
            "load_time_s": self.engine.load_time_s,
            "low_memory_mode": self.low_memory_mode,
            "idle_unload_s": self.idle_unload_s,
            "rss_mb": _current_rss_mb(),
            "peak_rss_mb": _peak_rss_mb(),
            "mlx_active_mb": active_mb,
            "mlx_peak_mb": peak_mb,
            "free_disk_gb": _free_disk_gb(),
            "busy": self.active_job_id is not None,
            "active_tasks": sum(1 for t in self._list_tasks() if t["status"] == "running"),
            "server": self.http_server.info(),
        }

    def _idle_watchdog(self) -> None:
        while not self.stop_event.wait(10.0):
            if self.idle_unload_s <= 0:
                continue
            with self.active_job_lock:
                busy = self.active_job_id is not None
            if not busy and (self.engine.is_loaded or self.kitten.is_loaded):
                if time.monotonic() - self.last_used_ts >= self.idle_unload_s:
                    self.logger.info("Idle timeout (%ds) reached; unloading TTS models.", self.idle_unload_s)
                    self.engine.unload()
                    self.kitten.unload()
                    self.send({"type": "event", "event": "status", "data": self._status_payload()})

    def handle_request(self, req: dict[str, Any]) -> None:
        req_id = str(req.get("id", ""))
        op = req.get("op")
        params = req.get("params") or {}

        try:
            if op == "ping":
                self.send({"type": "result", "id": req_id, "data": {"pong": True, **self._status_payload()}})
            elif op == "status":
                self.send({"type": "result", "id": req_id, "data": self._status_payload()})
            elif op == "discover":
                data = discover_all()
                data["status"] = self._status_payload()
                self.send({"type": "result", "id": req_id, "data": data})
            elif op == "set_config":
                if "precision" in params:
                    self.engine.set_precision(str(params["precision"]))
                if "low_memory_mode" in params:
                    self.low_memory_mode = bool(params["low_memory_mode"])
                if "idle_unload_s" in params:
                    self.idle_unload_s = max(0, int(params["idle_unload_s"]))
                self.send({"type": "result", "id": req_id, "data": self._status_payload()})
            elif op == "load_tts":
                self.engine.load()
                self.last_used_ts = time.monotonic()
                self.send({"type": "result", "id": req_id, "data": self._status_payload()})
            elif op == "unload_tts":
                self.engine.unload()
                self.kitten.unload()
                self.send({"type": "result", "id": req_id, "data": self._status_payload()})
            elif op == "cancel":
                with self.active_job_lock:
                    if self.cancel_event is not None:
                        self.cancel_event.set()
                self.send({"type": "result", "id": req_id, "data": {"cancelled": True}})
            elif op == "download_model":
                self._track_task(req_id, op, message=f"Downloading {params.get('repo_id', '')}")
                threading.Thread(target=self._run_download, args=(req_id, params), daemon=True).start()
            elif op == "delete_model":
                res = delete_model_cache(str(params["repo_id"]))
                disc = discover_all()
                res["discover"] = disc
                res["status"] = self._status_payload()
                self.send({"type": "result", "id": req_id, "data": res})
            elif op == "get_diagnostics":
                diag = run_diagnostics()
                diag["status"] = self._status_payload()
                diag["remote_workers"] = self.remote_workers.list_nodes(redact_token=True)
                self.send({"type": "result", "id": req_id, "data": diag})
            elif op == "get_compute_devices":
                devices = detect_compute_devices()
                self.send({"type": "result", "id": req_id, "data": {"devices": devices, "status": self._status_payload()}})
            elif op == "task_queue":
                self.send({"type": "result", "id": req_id, "data": {"tasks": self._list_tasks(), "status": self._status_payload()}})
            elif op == "read_logs":
                limit = max(20, min(1000, int(params.get("lines", 200))))
                log_file = self.app_support / "logs" / "backend.log"
                lines = log_file.read_text(errors="replace").splitlines()[-limit:] if log_file.exists() else []
                self.send({"type": "result", "id": req_id, "data": {"lines": lines, "log_path": str(log_file)}})
            elif op == "transcribe":
                self._track_task(req_id, op, message="Transcribing audio")
                threading.Thread(target=self._run_transcribe, args=(req_id, params), daemon=True).start()
            elif op == "translate":
                self._track_task(req_id, op, message="Translating text")
                threading.Thread(target=self._run_translate, args=(req_id, params), daemon=True).start()
            elif op == "dub_media":
                self._track_task(req_id, op, message="Dubbing media")
                threading.Thread(target=self._run_dub, args=(req_id, params), daemon=True).start()
            elif op == "encode_profile":
                self._track_task(req_id, op, message="Encoding cloned voice")
                threading.Thread(target=self._run_encode_profile, args=(req_id, params), daemon=True).start()
            elif op == "synthesize":
                self._track_task(req_id, op, message="Synthesizing speech")
                threading.Thread(target=self._run_synthesize, args=(req_id, params), daemon=True).start()
            elif op == "synthesize_dialogue":
                self._track_task(req_id, op, message="Generating dialogue")
                threading.Thread(target=self._run_dialogue, args=(req_id, params), daemon=True).start()
            elif op == "analyze_voice":
                threading.Thread(target=self._run_analyze_voice, args=(req_id, params), daemon=True).start()
            elif op == "apply_fx":
                self._track_task(req_id, op, message="Applying FX")
                threading.Thread(target=self._run_apply_fx, args=(req_id, params), daemon=True).start()
            elif op == "remove_noise":
                self._track_task(req_id, op, message="Removing background noise")
                threading.Thread(target=self._run_remove_noise, args=(req_id, params), daemon=True).start()
            elif op == "separate_stems":
                self._track_task(req_id, op, message="Separating vocal stems")
                threading.Thread(target=self._run_separate_stems, args=(req_id, params), daemon=True).start()
            elif op == "edit_audio":
                self._track_task(req_id, op, message="Editing audio clip")
                threading.Thread(target=self._run_edit_audio, args=(req_id, params), daemon=True).start()
            elif op == "mix_timeline":
                self._track_task(req_id, op, message="Mixing timeline tracks")
                threading.Thread(target=self._run_mix_timeline, args=(req_id, params), daemon=True).start()
            elif op == "stitch_audio":
                self._track_task(req_id, op, message="Stitching audio chapters")
                threading.Thread(target=self._run_stitch_audio, args=(req_id, params), daemon=True).start()
            elif op == "voice_convert":
                self._track_task(req_id, op, message="Converting voice")
                threading.Thread(target=self._run_voice_convert, args=(req_id, params), daemon=True).start()
            elif op == "export_profile_bundle":
                res = export_voice_profile_bundle(dict(params["profile"]), str(params["out_zip_path"]))
                self.send({"type": "result", "id": req_id, "data": res})
            elif op == "import_profile_bundle":
                prof = import_voice_profile_bundle(str(params["zip_path"]), self.app_support / "profiles")
                self.send({"type": "result", "id": req_id, "data": {"profile": prof}})
            elif op == "export_backup":
                res = export_workspace_backup(self.app_support, str(params["out_zip_path"]))
                self.send({"type": "result", "id": req_id, "data": res})
            elif op == "restore_backup":
                res = restore_workspace_backup(str(params["zip_path"]), self.app_support)
                self.send({"type": "result", "id": req_id, "data": res})
            elif op == "workers_list":
                workers = self.remote_workers.list_nodes(redact_token=True)
                self.send({"type": "result", "id": req_id, "data": {"workers": workers}})
            elif op == "workers_register":
                node = self.remote_workers.register(
                    name=str(params["name"]),
                    url=str(params["url"]),
                    auth_token=str(params.get("auth_token", "")),
                    priority=int(params.get("priority", 1)),
                    concurrency_limit=int(params.get("concurrency_limit", 2)),
                    probe=bool(params.get("probe", True)),
                )
                workers = self.remote_workers.list_nodes(redact_token=True)
                self.send({"type": "result", "id": req_id, "data": {"worker": node, "workers": workers}})
            elif op == "workers_probe":
                workers = self.remote_workers.probe_all()
                self.send({"type": "result", "id": req_id, "data": {"workers": workers}})
            elif op == "workers_remove":
                removed = self.remote_workers.remove(str(params["worker_id"]))
                workers = self.remote_workers.list_nodes(redact_token=True)
                self.send({"type": "result", "id": req_id, "data": {"removed": removed, "workers": workers}})
            elif op == "workers_dispatch":
                self._track_task(req_id, op, message="Dispatching synthesis to remote GPU worker")
                threading.Thread(target=self._run_remote_dispatch, args=(req_id, params), daemon=True).start()
            elif op == "start_server":
                info = self.http_server.start(
                    host=params.get("host", "127.0.0.1"),
                    port=int(params.get("port", 8765)),
                    auth_token=params.get("auth_token"),
                )
                self.send({"type": "result", "id": req_id, "data": {"server": info, "status": self._status_payload()}})
            elif op == "export_audio":
                out_path = export_audio_file(
                    wav_path=params["wav_path"],
                    out_path=params["out_path"],
                    fmt=params.get("format", "mp3"),
                    bitrate=params.get("bitrate", "192k"),
                )
                self.send({"type": "result", "id": req_id, "data": {"out_path": out_path}})
            elif op == "extract_preview_wav":
                wav = load_audio_24k(
                    params["source_path"],
                    start_s=params.get("start_s"),
                    end_s=params.get("end_s"),
                )
                dur_s = write_wav(params["out_wav_path"], wav, 24000)
                self.send({"type": "result", "id": req_id, "data": {"wav_path": params["out_wav_path"], "duration_s": dur_s}})
            elif op == "adapters_list":
                adapters = AdapterRegistry().list_catalog()
                self.send({"type": "result", "id": req_id, "data": {"adapters": adapters}})
            elif op == "score_reference":
                rep = score_reference_quality(
                    str(params["audio_path"]),
                    start_s=params.get("start_s"),
                    end_s=params.get("end_s"),
                )
                self.send({"type": "result", "id": req_id, "data": rep})
            elif op == "import_document":
                chapters = extract_chapters_from_document(str(params["path"]), int(params.get("max_chars", 3500)))
                self.send({"type": "result", "id": req_id, "data": {"chapters": chapters}})
            elif op == "run_workflow":
                self._track_task(req_id, op, message="Executing audio workflow recipe")
                res = execute_safe_recipe(dict(params["recipe"]), self.app_support / "workflow_outputs", worker_server=self)
                res["status"] = self._status_payload()
                self.send({"type": "result", "id": req_id, "data": res})
            elif op == "stop_server":
                info = self.http_server.stop()
                self.send({"type": "result", "id": req_id, "data": {"server": info, "status": self._status_payload()}})
            elif op == "shutdown":
                self.stop_event.set()
                self.http_server.stop()
                self.engine.unload()
                self.kitten.unload()
                self.send({"type": "result", "id": req_id, "data": {"shutdown": True}})
                raise SystemExit(0)
            else:
                self.send({"type": "error", "id": req_id, "message": f"Unknown operation: {op!r}"})
        except SystemExit:
            raise
        except Exception as exc:
            self.logger.exception("Request %s (%s) failed", req_id, op)
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}"})

    def _run_download(self, req_id: str, params: dict[str, Any]) -> None:
        try:
            repo_id = str(params["repo_id"])
            res = download_model_from_hf(
                repo_id,
                progress_cb=lambda msg: self.send({"type": "progress", "id": req_id, "stage": "downloading", "message": msg, "percent": 35.0}),
            )
            res["status"] = self._status_payload()
            self.send({"type": "result", "id": req_id, "data": res})
        except Exception as exc:
            self.logger.exception("Model download failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}"})

    def _run_faster_whisper_subprocess(self, model_id: str, params: dict[str, Any], allow_fallback: bool = True) -> dict:
        if self.low_memory_mode and self.engine.is_loaded:
            self.engine.unload()
            self.send({"type": "event", "event": "status", "data": self._status_payload()})

        cmd = [sys.executable, "-B", str(BACKEND_DIR / "asr_engine.py"), "--audio", params["audio_path"], "--model", model_id]
        if params.get("language"):
            cmd.extend(["--language", str(params["language"])])
        if params.get("start_s") is not None:
            cmd.extend(["--start", str(params["start_s"])])
        if params.get("end_s") is not None:
            cmd.extend(["--end", str(params["end_s"])])
        if params.get("auto_trim_long", True):
            cmd.append("--auto-trim")
        if not allow_fallback:
            cmd.append("--no-fallback")
        proc = subprocess.run(cmd, capture_output=True, text=True)
        if proc.returncode != 0:
            raise RuntimeError(proc.stderr.strip() or "ASR subprocess failed")
        return json.loads(proc.stdout.strip().splitlines()[-1])

    def _run_transcribe_sync(self, params: dict[str, Any]) -> dict:
        requested_id = params.get("model_id", "sherpa-parakeet-v3")
        language = params.get("language")
        candidates = resolve_asr_candidates(requested_id, language=language)
        last_res: Optional[dict] = None

        for cand in candidates:
            if cand.engine == "faster-whisper":
                res = self._run_faster_whisper_subprocess(cand.id, params, allow_fallback=False)
            else:
                res = transcribe_reference(
                    audio_path=params["audio_path"],
                    model_id=cand.id,
                    language=language,
                    start_s=params.get("start_s"),
                    end_s=params.get("end_s"),
                    auto_trim_long=bool(params.get("auto_trim_long", True)),
                    allow_fallback=False,
                )
            last_res = res
            if str(res.get("text") or "").strip():
                return res
            self.logger.warning(
                "ASR candidate %s returned empty speech (lang=%s); trying next installed ASR model",
                cand.id,
                language,
            )

        assert last_res is not None
        return last_res

    def _run_transcribe(self, req_id: str, params: dict[str, Any]) -> None:
        try:
            self.send({"type": "progress", "id": req_id, "stage": "transcribing", "message": "Transcribing audio locally...", "percent": 25.0})
            res = self._run_transcribe_sync(params)
            self.send({"type": "result", "id": req_id, "data": res})
        except Exception as exc:
            self.logger.exception("Transcription failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}"})

    def _run_translate(self, req_id: str, params: dict[str, Any]) -> None:
        try:
            if self.low_memory_mode and self.engine.is_loaded:
                self.engine.unload()
                self.send({"type": "event", "event": "status", "data": self._status_payload()})
            self.send({"type": "progress", "id": req_id, "stage": "translating", "message": "Translating offline with NLLB-200...", "percent": 30.0})
            cmd = [
                sys.executable,
                str(BACKEND_DIR / "translate_engine.py"),
                "--text", params["text"],
                "--src", params.get("src_lang", "English"),
                "--tgt", params.get("tgt_lang", "Hindi"),
            ]
            proc = subprocess.run(cmd, capture_output=True, text=True)
            if proc.returncode != 0:
                raise RuntimeError(proc.stderr.strip() or "NLLB translation failed")
            res = json.loads(proc.stdout.strip().splitlines()[-1])
            self.send({"type": "result", "id": req_id, "data": res})
        except Exception as exc:
            self.logger.exception("Translation failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}"})

    def _run_dub(self, req_id: str, params: dict[str, Any]) -> None:
        cancel_ev = threading.Event()
        with self.active_job_lock:
            if self.active_job_id is not None:
                self.send({"type": "error", "id": req_id, "message": "Another generation job is already active."})
                return
            self.active_job_id = req_id
            self.cancel_event = cancel_ev
        try:
            t0 = time.perf_counter()
            self.send({"type": "progress", "id": req_id, "stage": "transcribing", "message": "Step 1/3: Transcribing source media...", "percent": 15.0})
            asr = self._run_transcribe_sync({
                "audio_path": params["source_path"],
                "model_id": params.get("asr_model_id", "sherpa-parakeet-v3"),
                "auto_trim_long": False,
            })
            if cancel_ev.is_set():
                raise CancelledError("Dubbing cancelled.")

            self.send({"type": "progress", "id": req_id, "stage": "translating", "message": "Step 2/3: Translating script offline...", "percent": 40.0})
            if self.low_memory_mode and self.engine.is_loaded:
                self.engine.unload()
            cmd = [
                sys.executable,
                str(BACKEND_DIR / "translate_engine.py"),
                "--text", asr["text"],
                "--src", params.get("src_lang", "English"),
                "--tgt", params.get("tgt_lang", "Hindi"),
            ]
            proc = subprocess.run(cmd, capture_output=True, text=True)
            if proc.returncode != 0:
                raise RuntimeError(proc.stderr.strip() or "Translation failed")
            tr = json.loads(proc.stdout.strip().splitlines()[-1])
            if cancel_ev.is_set():
                raise CancelledError("Dubbing cancelled.")

            self.send({"type": "progress", "id": req_id, "stage": "synthesizing", "message": "Step 3/3: Synthesizing dubbed voice-over...", "percent": 65.0})
            out_wav = params["output_wav_path"]
            with self.synth_api_lock:
                syn = self.engine.synthesize(
                    text=tr["translated_text"],
                    output_wav_path=out_wav,
                    language=params.get("tgt_lang_code", "None"),
                    instruct=params.get("instruct"),
                    prompt_path=params.get("prompt_path"),
                    ref_text=params.get("ref_text"),
                    num_steps=int(params.get("num_steps", 24)),
                    speed=float(params.get("speed", 1.0)),
                    cancel_event=cancel_ev,
                    progress_cb=lambda ev: self.send({"type": "progress", "id": req_id, "stage": ev["stage"], "message": ev["message"], "percent": 60.0 + ev["percent"] * 0.35}),
                )

            out_video = params.get("output_video_path")
            if out_video and Path(params["source_path"]).suffix.lower() in (".mp4", ".mov", ".mkv"):
                mux_dubbed_audio_to_video(
                    params["source_path"],
                    out_wav,
                    out_video,
                    keep_bg_mix=bool(params.get("keep_bg_mix", False)),
                    bg_volume=float(params.get("bg_volume", 0.18)),
                )

            self.last_used_ts = time.monotonic()
            self.send({
                "type": "result",
                "id": req_id,
                "data": {
                    "source_text": asr["text"],
                    "translated_text": tr["translated_text"],
                    "wav_path": out_wav,
                    "video_path": out_video if (out_video and Path(out_video).exists()) else None,
                    "duration_s": syn["duration_s"],
                    "elapsed_s": round(time.perf_counter() - t0, 3),
                    "status": self._status_payload(),
                },
            })
        except CancelledError as exc:
            self.send({"type": "error", "id": req_id, "cancelled": True, "message": str(exc), "status": self._status_payload()})
        except Exception as exc:
            self.logger.exception("Dubbing failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}", "status": self._status_payload()})
        finally:
            with self.active_job_lock:
                self.active_job_id = None
                self.cancel_event = None

    def _run_encode_profile(self, req_id: str, params: dict[str, Any]) -> None:
        with self.active_job_lock:
            if self.active_job_id is not None:
                self.send({"type": "error", "id": req_id, "message": "Another job is running."})
                return
            self.active_job_id = req_id
        try:
            res = self.engine.encode_voice_clone_prompt(
                ref_audio_path=params["ref_audio_path"],
                ref_text=params["ref_text"],
                prompt_out_path=params["prompt_out_path"],
                preview_wav_out_path=params.get("preview_wav_out_path"),
                clip_start_s=params.get("clip_start_s"),
                clip_end_s=params.get("clip_end_s"),
            )
            self.last_used_ts = time.monotonic()
            res["status"] = self._status_payload()
            self.send({"type": "result", "id": req_id, "data": res})
        except Exception as exc:
            self.logger.exception("Profile encode failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}"})
        finally:
            with self.active_job_lock:
                self.active_job_id = None

    def _run_synthesize(self, req_id: str, params: dict[str, Any]) -> None:
        cancel_ev = threading.Event()
        with self.active_job_lock:
            if self.active_job_id is not None:
                self.send({"type": "error", "id": req_id, "message": "Another generation is already in progress."})
                return
            self.active_job_id = req_id
            self.cancel_event = cancel_ev
        try:
            parsed = parse_ssml_to_engine_text(str(params["text"]))
            clean_text = parsed["text"] or str(params["text"])
            lang_param = resolve_synthesis_language(str(params.get("language", "None")), parsed)
            eff_speed = max(0.65, min(1.5, float(params.get("speed", 1.0)) * float(parsed.get("speed_multiplier", 1.0))))
            engine_id = params.get("engine_id", "omnivoice-mlx")
            with self.synth_api_lock:
                if engine_id == "kitten-tts-mini":
                    res = self.kitten.synthesize(
                        text=clean_text,
                        output_wav_path=params["output_wav_path"],
                        voice=params.get("kitten_voice", "Jasper"),
                        speed=eff_speed,
                        pronunciation_rules=params.get("pronunciation_rules"),
                        master_audio=bool(params.get("master_audio", True)),
                        cancel_event=cancel_ev,
                        progress_cb=lambda ev: self.send({"type": "progress", "id": req_id, **ev}),
                    )
                else:
                    res = self.engine.synthesize(
                        text=clean_text,
                        output_wav_path=params["output_wav_path"],
                        language=lang_param,
                        instruct=params.get("instruct"),
                        prompt_path=params.get("prompt_path"),
                        ref_audio_path=params.get("ref_audio_path"),
                        ref_text=params.get("ref_text"),
                        num_steps=int(params.get("num_steps", 32)),
                        guidance_scale=float(params.get("guidance_scale", 2.0)),
                        speed=eff_speed,
                        seed=params.get("seed"),
                        pronunciation_rules=params.get("pronunciation_rules"),
                        master_audio=bool(params.get("master_audio", True)),
                        cancel_event=cancel_ev,
                        progress_cb=lambda ev: self.send({"type": "progress", "id": req_id, **ev}),
                    )
            self.last_used_ts = time.monotonic()
            fx_preset = params.get("fx_preset")
            pitch_semitones = float(params.get("pitch_semitones", 0.0))
            if (fx_preset and fx_preset not in ("raw", "studio_clean")) or abs(pitch_semitones) >= 0.05 or params.get("trim_silence") is False:
                fx_res = apply_studio_fx(
                    source_path=params["output_wav_path"],
                    out_wav_path=params["output_wav_path"],
                    preset=str(fx_preset or "studio_clean"),
                    pitch_semitones=pitch_semitones,
                    trim_silence=bool(params.get("trim_silence", True)),
                )
                res["duration_s"] = fx_res["duration_s"]
                res["fx_preset"] = fx_res["preset"]
            res["qc"] = inspect_audio_qc(params["output_wav_path"])
            res["status"] = self._status_payload()
            self.send({"type": "result", "id": req_id, "data": res})
        except CancelledError as exc:
            self.send({"type": "error", "id": req_id, "cancelled": True, "message": str(exc), "status": self._status_payload()})
        except Exception as exc:
            self.logger.exception("Synthesize failed")
            self.send({"type": "error", "id": req_id, "cancelled": False, "message": f"{type(exc).__name__}: {exc}", "status": self._status_payload()})
        finally:
            with self.active_job_lock:
                self.active_job_id = None
                self.cancel_event = None

    def _run_dialogue(self, req_id: str, params: dict[str, Any]) -> None:
        cancel_ev = threading.Event()
        with self.active_job_lock:
            if self.active_job_id is not None:
                self.send({"type": "error", "id": req_id, "message": "Another generation is already in progress."})
                return
            self.active_job_id = req_id
            self.cancel_event = cancel_ev
        try:
            t0 = time.perf_counter()
            turns = parse_multispeaker_script(params["script"])
            if not turns:
                raise ValueError("Dialogue script has no lines.")
            speaker_map: dict[str, dict] = params.get("speaker_map", {})
            pause_ms = int(params.get("turn_pause_ms", 280))
            parts = []
            pauses = []
            total = len(turns)
            with self.synth_api_lock:
                for idx, (spk, line_text) in enumerate(turns):
                    if cancel_ev.is_set():
                        raise CancelledError("Dialogue cancelled.")
                    cfg = speaker_map.get(spk) or speaker_map.get("Default") or {}
                    self.send({
                        "type": "progress",
                        "id": req_id,
                        "stage": "synthesizing",
                        "message": f"Speaker '{spk}' (turn {idx + 1}/{total})...",
                        "percent": round(5.0 + (idx / total) * 90.0, 1),
                        "chunk": idx + 1,
                        "total_chunks": total,
                    })
                    turn_parsed = parse_ssml_to_engine_text(line_text)
                    turn_lang = resolve_synthesis_language(str(cfg.get("language", params.get("language", "None"))), turn_parsed)
                    arr, _ = self.engine.synthesize_array(
                        text=turn_parsed["text"] or line_text,
                        language=turn_lang,
                        instruct=cfg.get("instruct", "male, middle-aged, low pitch"),
                        prompt_path=cfg.get("prompt_path"),
                        ref_text=cfg.get("ref_text"),
                        num_steps=int(params.get("num_steps", 24)),
                        speed=float(params.get("speed", 1.0)),
                        pronunciation_rules=params.get("pronunciation_rules"),
                        master_audio=bool(params.get("master_audio", True)),
                        cancel_event=cancel_ev,
                    )
                    parts.append(arr)
                    pauses.append(pause_ms if idx < total - 1 else 0)

            combined = crossfade_concat(parts, pauses, 24000)
            dur = write_wav(params["output_wav_path"], combined, 24000)
            elapsed = round(time.perf_counter() - t0, 3)
            self.last_used_ts = time.monotonic()
            self.send({
                "type": "result",
                "id": req_id,
                "data": {
                    "wav_path": params["output_wav_path"],
                    "duration_s": dur,
                    "generation_time_s": elapsed,
                    "rtf": round(dur / elapsed, 3) if elapsed > 0 else 0.0,
                    "turns": total,
                    "qc": inspect_audio_qc(params["output_wav_path"]),
                    "status": self._status_payload(),
                },
            })
        except CancelledError as exc:
            self.send({"type": "error", "id": req_id, "cancelled": True, "message": str(exc), "status": self._status_payload()})
        except Exception as exc:
            self.logger.exception("Dialogue failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}", "status": self._status_payload()})
        finally:
            with self.active_job_lock:
                self.active_job_id = None
                self.cancel_event = None

    def _run_analyze_voice(self, req_id: str, params: dict[str, Any]) -> None:
        try:
            source_path = params["source_path"]
            start_s = params.get("start_s")
            end_s = params.get("end_s")
            metrics = analyze_audio_characteristics(source_path, start_s=start_s, end_s=end_s)
            if params.get("transcribe", True):
                try:
                    asr = self._run_transcribe_sync({
                        "audio_path": source_path,
                        "model_id": params.get("asr_model_id", "sherpa-parakeet-v3"),
                        "language": params.get("language"),
                        "start_s": start_s,
                        "end_s": end_s,
                        "auto_trim_long": start_s is None and end_s is None,
                    })
                    metrics["transcript"] = asr.get("text", "")
                    metrics["language"] = asr.get("language", "")
                except Exception:
                    metrics["transcript"] = ""
                    metrics["language"] = ""
            metrics["status"] = self._status_payload()
            self.send({"type": "result", "id": req_id, "data": metrics})
        except Exception as exc:
            self.logger.exception("Analyze voice failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}"})

    def _run_apply_fx(self, req_id: str, params: dict[str, Any]) -> None:
        try:
            self.send({"type": "progress", "id": req_id, "stage": "fx", "message": "Applying studio mastering FX chain...", "percent": 50.0})
            res = apply_studio_fx(
                source_path=params["source_path"],
                out_wav_path=params["out_wav_path"],
                preset=params.get("preset", "studio_clean"),
                highpass_hz=params.get("highpass_hz"),
                warmth_db=params.get("warmth_db"),
                clarity_db=params.get("clarity_db"),
                pitch_semitones=float(params.get("pitch_semitones", 0.0)),
                tempo=float(params.get("tempo", 1.0)),
                trim_silence=bool(params.get("trim_silence", True)),
                fade_in_ms=int(params.get("fade_in_ms", 12)),
                fade_out_ms=int(params.get("fade_out_ms", 24)),
                normalize=params.get("normalize"),
            )
            res["status"] = self._status_payload()
            self.send({"type": "result", "id": req_id, "data": res})
        except Exception as exc:
            self.logger.exception("Apply FX failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}"})

    def _run_stitch_audio(self, req_id: str, params: dict[str, Any]) -> None:
        try:
            self.send({"type": "progress", "id": req_id, "stage": "stitching", "message": "Mastering and compiling audiobook chapters...", "percent": 60.0})
            res = concat_audio_files(
                wav_paths=list(params["wav_paths"]),
                out_wav_path=params["out_wav_path"],
                pause_ms=int(params.get("pause_ms", 450)),
                master_audio=bool(params.get("master_audio", True)),
            )
            res["status"] = self._status_payload()
            self.send({"type": "result", "id": req_id, "data": res})
        except Exception as exc:
            self.logger.exception("Stitch audio failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}"})

    def _run_voice_convert(self, req_id: str, params: dict[str, Any]) -> None:
        cancel_ev = threading.Event()
        with self.active_job_lock:
            if self.active_job_id is not None:
                self.send({"type": "error", "id": req_id, "message": "Another generation job is already active."})
                return
            self.active_job_id = req_id
            self.cancel_event = cancel_ev
        try:
            t0 = time.perf_counter()
            self.send({"type": "progress", "id": req_id, "stage": "transcribing", "message": "Step 1/2: Capturing source speech...", "percent": 20.0})
            asr = self._run_transcribe_sync({
                "audio_path": params["source_path"],
                "model_id": params.get("asr_model_id", "sherpa-parakeet-v3"),
                "auto_trim_long": False,
            })
            text = (asr.get("text") or "").strip()
            if not text:
                raise ValueError("No intelligible speech detected in source audio.")
            if cancel_ev.is_set():
                raise CancelledError("Voice conversion cancelled.")

            if params.get("translate_target_lang"):
                if self.low_memory_mode and self.engine.is_loaded:
                    self.engine.unload()
                cmd = [
                    sys.executable,
                    str(BACKEND_DIR / "translate_engine.py"),
                    "--text", text,
                    "--src", params.get("src_lang", "English"),
                    "--tgt", params["translate_target_lang"],
                ]
                proc = subprocess.run(cmd, capture_output=True, text=True)
                if proc.returncode == 0 and proc.stdout.strip():
                    text = json.loads(proc.stdout.strip().splitlines()[-1])["translated_text"]

            self.send({"type": "progress", "id": req_id, "stage": "synthesizing", "message": "Step 2/2: Re-voicing into target voice...", "percent": 55.0})
            out_wav = params["output_wav_path"]
            engine_id = params.get("engine_id", "omnivoice-mlx")
            with self.synth_api_lock:
                if engine_id == "kitten-tts-mini":
                    syn = self.kitten.synthesize(
                        text=text,
                        output_wav_path=out_wav,
                        voice=params.get("kitten_voice", "Jasper"),
                        speed=float(params.get("speed", 1.0)),
                        master_audio=True,
                        cancel_event=cancel_ev,
                    )
                else:
                    syn = self.engine.synthesize(
                        text=text,
                        output_wav_path=out_wav,
                        language=params.get("language", "None"),
                        instruct=params.get("instruct"),
                        prompt_path=params.get("prompt_path"),
                        ref_text=params.get("ref_text"),
                        num_steps=int(params.get("num_steps", 24)),
                        speed=float(params.get("speed", 1.0)),
                        master_audio=True,
                        cancel_event=cancel_ev,
                    )
            self.last_used_ts = time.monotonic()
            self.send({
                "type": "result",
                "id": req_id,
                "data": {
                    "source_text": asr.get("text", ""),
                    "final_text": text,
                    "wav_path": out_wav,
                    "duration_s": syn["duration_s"],
                    "elapsed_s": round(time.perf_counter() - t0, 3),
                    "status": self._status_payload(),
                },
            })
        except CancelledError as exc:
            self.send({"type": "error", "id": req_id, "cancelled": True, "message": str(exc), "status": self._status_payload()})
        except Exception as exc:
            self.logger.exception("Voice conversion failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}", "status": self._status_payload()})
        finally:
            with self.active_job_lock:
                self.active_job_id = None
                self.cancel_event = None

    def _run_remove_noise(self, req_id: str, params: dict[str, Any]) -> None:
        try:
            self.send({"type": "progress", "id": req_id, "stage": "denoise", "message": "Running spectral noise suppression...", "percent": 45.0})
            res = remove_background_noise(
                source_path=params["source_path"],
                out_wav_path=params["out_wav_path"],
                noise_floor_db=float(params.get("noise_floor_db", -26.0)),
                highpass_hz=int(params.get("highpass_hz", 85)),
            )
            res["status"] = self._status_payload()
            self.send({"type": "result", "id": req_id, "data": res})
        except Exception as exc:
            self.logger.exception("Remove noise failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}"})

    def _run_separate_stems(self, req_id: str, params: dict[str, Any]) -> None:
        try:
            self.send({"type": "progress", "id": req_id, "stage": "stems", "message": "Separating foreground vocals and background stems...", "percent": 45.0})
            res = separate_vocals_and_accompaniment(
                source_path=params["source_path"],
                vocal_out_wav=params["vocal_out_wav"],
                music_out_wav=params["music_out_wav"],
            )
            res["status"] = self._status_payload()
            self.send({"type": "result", "id": req_id, "data": res})
        except Exception as exc:
            self.logger.exception("Stem separation failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}"})

    def _run_edit_audio(self, req_id: str, params: dict[str, Any]) -> None:
        try:
            self.send({"type": "progress", "id": req_id, "stage": "edit", "message": "Rendering audio clip edit...", "percent": 45.0})
            res = edit_audio_clip(
                source_path=params["source_path"],
                out_wav_path=params["out_wav_path"],
                trim_start_s=params.get("trim_start_s"),
                trim_end_s=params.get("trim_end_s"),
                gain_db=float(params.get("gain_db", 0.0)),
                fade_in_ms=int(params.get("fade_in_ms", 0)),
                fade_out_ms=int(params.get("fade_out_ms", 0)),
                speed=float(params.get("speed", 1.0)),
                reverse=bool(params.get("reverse", False)),
            )
            res["status"] = self._status_payload()
            self.send({"type": "result", "id": req_id, "data": res})
        except Exception as exc:
            self.logger.exception("Edit audio failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}"})

    def _run_mix_timeline(self, req_id: str, params: dict[str, Any]) -> None:
        try:
            self.send({"type": "progress", "id": req_id, "stage": "mix", "message": "Mixing multi-track timeline...", "percent": 50.0})
            res = mix_timeline_tracks(
                clips=list(params["clips"]),
                out_wav_path=params["out_wav_path"],
                master_audio=bool(params.get("master_audio", True)),
            )
            res["status"] = self._status_payload()
            self.send({"type": "result", "id": req_id, "data": res})
        except Exception as exc:
            self.logger.exception("Timeline mix failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}"})

    def _run_remote_dispatch(self, req_id: str, params: dict[str, Any]) -> None:
        try:
            self.send({"type": "progress", "id": req_id, "stage": "remote", "message": "Submitting synthesis job to remote worker node...", "percent": 35.0})
            res = self.remote_workers.dispatch_speech(
                worker_id=str(params.get("worker_id", "auto")),
                payload=dict(params.get("payload") or {}),
                out_wav_path=str(params["out_wav_path"]),
                retries=int(params.get("retries", 1)),
            )
            res["qc"] = inspect_audio_qc(res["wav_path"])
            res["status"] = self._status_payload()
            self.send({"type": "result", "id": req_id, "data": res})
        except Exception as exc:
            self.logger.exception("Remote dispatch failed")
            self.send({"type": "error", "id": req_id, "message": f"{type(exc).__name__}: {exc}"})


def main() -> int:
    out_fd = os.dup(1)
    os.dup2(2, 1)
    out_stream = os.fdopen(out_fd, "wb")

    app_support = default_app_support_dir()
    logger = _setup_logging(app_support / "logs")
    logger.info("Zalvik Voice worker starting (pid=%d)", os.getpid())

    server = WorkerServer(out_stream, logger)
    init_data = discover_all()
    init_data["status"] = server._status_payload()
    server.send({"type": "ready", "pid": os.getpid(), "data": init_data})

    try:
        for raw_line in sys.stdin.buffer:
            line = raw_line.decode("utf-8", errors="replace").strip()
            if not line:
                continue
            try:
                req = json.loads(line)
            except json.JSONDecodeError as exc:
                server.send({"type": "error", "id": "", "message": f"Invalid JSON: {exc}"})
                continue
            server.handle_request(req)
    except (SystemExit, KeyboardInterrupt):
        pass
    finally:
        server.stop_event.set()
        server.http_server.stop()
        server.engine.unload()
        server.kitten.unload()
        logger.info("Zalvik Voice worker exited cleanly.")
        try:
            out_stream.flush()
            logging.shutdown()
        except Exception:
            pass
    os._exit(0)


if __name__ == "__main__":
    raise SystemExit(main())
