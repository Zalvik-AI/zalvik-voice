"""Open-source distributed remote worker registry, health probing, and authenticated job routing."""
from __future__ import annotations

import json
import time
import urllib.error
import urllib.request
import uuid
from dataclasses import asdict, dataclass, field
from pathlib import Path
from typing import Any, Optional


@dataclass
class RemoteWorkerNode:
    id: str
    name: str
    url: str
    auth_token: str = ""
    device_summary: str = "Unknown"
    gpu_mem_mb: float = 0.0
    ram_gb: float = 0.0
    models: list[str] = field(default_factory=list)
    priority: int = 1
    concurrency_limit: int = 2
    status: str = "unknown"  # online | offline | degraded | unknown
    last_latency_ms: Optional[float] = None
    last_seen_ts: Optional[float] = None
    active_jobs: int = 0
    last_error: str = ""

    def to_dict(self, redact_token: bool = True) -> dict[str, Any]:
        d = asdict(self)
        if redact_token and self.auth_token:
            d["auth_token"] = "••••" + self.auth_token[-4:] if len(self.auth_token) >= 4 else "••••"
        return d


class RemoteWorkerRegistry:
    def __init__(self, store_path: Path):
        self.store_path = store_path
        self.workers: list[RemoteWorkerNode] = []
        self._load()

    def _load(self) -> None:
        if not self.store_path.exists():
            self.workers = []
            return
        try:
            raw = json.loads(self.store_path.read_text(encoding="utf-8"))
            self.workers = [RemoteWorkerNode(**item) for item in raw]
        except Exception:
            self.workers = []

    def _save(self) -> None:
        self.store_path.parent.mkdir(parents=True, exist_ok=True)
        payload = [asdict(w) for w in self.workers]
        self.store_path.write_text(json.dumps(payload, indent=2), encoding="utf-8")

    def list_nodes(self, redact_token: bool = True) -> list[dict[str, Any]]:
        return [w.to_dict(redact_token=redact_token) for w in self.workers]

    def register(
        self,
        name: str,
        url: str,
        auth_token: str = "",
        priority: int = 1,
        concurrency_limit: int = 2,
        probe: bool = True,
    ) -> dict[str, Any]:
        clean_url = url.strip().rstrip("/")
        if not (clean_url.startswith("http://") or clean_url.startswith("https://")):
            raise ValueError("Worker URL must start with http:// or https://")
        existing = next((w for w in self.workers if w.url == clean_url), None)
        if existing:
            existing.name = name.strip() or existing.name
            if auth_token:
                existing.auth_token = auth_token.strip()
            existing.priority = max(1, int(priority))
            existing.concurrency_limit = max(1, int(concurrency_limit))
            node = existing
        else:
            node = RemoteWorkerNode(
                id=str(uuid.uuid4())[:8],
                name=name.strip() or clean_url,
                url=clean_url,
                auth_token=auth_token.strip(),
                priority=max(1, int(priority)),
                concurrency_limit=max(1, int(concurrency_limit)),
            )
            self.workers.append(node)
        if probe:
            self.probe_node(node)
        self._save()
        return node.to_dict(redact_token=True)

    def remove(self, worker_id: str) -> bool:
        before = len(self.workers)
        self.workers = [w for w in self.workers if w.id != worker_id]
        if len(self.workers) != before:
            self._save()
            return True
        return False

    def probe_by_id(self, worker_id: str, timeout: float = 4.0) -> dict[str, Any]:
        node = next((w for w in self.workers if w.id == worker_id), None)
        if not node:
            raise ValueError(f"Unknown worker id: {worker_id}")
        self.probe_node(node, timeout=timeout)
        self._save()
        return node.to_dict(redact_token=True)

    def probe_node(self, node: RemoteWorkerNode, timeout: float = 4.0) -> RemoteWorkerNode:
        t0 = time.perf_counter()
        headers = {}
        if node.auth_token:
            headers["Authorization"] = f"Bearer {node.auth_token}"
        try:
            req = urllib.request.Request(f"{node.url}/health", headers=headers, method="GET")
            with urllib.request.urlopen(req, timeout=timeout) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            node.last_latency_ms = round((time.perf_counter() - t0) * 1000.0, 1)
            node.last_seen_ts = time.time()
            node.status = "online"
            node.last_error = ""
            if isinstance(data, dict):
                if "device" in data:
                    node.device_summary = str(data["device"])
                if "gpu_mem_mb" in data:
                    node.gpu_mem_mb = float(data["gpu_mem_mb"])
                if "ram_gb" in data:
                    node.ram_gb = float(data["ram_gb"])
                if "models" in data and isinstance(data["models"], list):
                    node.models = [str(m) for m in data["models"]]
                if "active_jobs" in data:
                    node.active_jobs = int(data["active_jobs"])
        except Exception as exc:
            node.status = "offline"
            node.last_latency_ms = None
            node.last_error = f"{type(exc).__name__}: {exc}"
        return node

    def probe_all(self) -> list[dict[str, Any]]:
        for w in self.workers:
            self.probe_node(w)
        self._save()
        return self.list_nodes(redact_token=True)

    def _select_node(self, worker_id: str) -> RemoteWorkerNode:
        if worker_id and worker_id != "auto":
            node = next((w for w in self.workers if w.id == worker_id), None)
            if not node:
                raise ValueError(f"Unknown remote worker id: {worker_id}")
            return node
        self.probe_all()
        candidates = [w for w in self.workers if w.status == "online"]
        if not candidates:
            raise RuntimeError("No online remote workers available.")
        candidates.sort(key=lambda w: (w.active_jobs / max(1, w.concurrency_limit), w.priority, w.last_latency_ms or 9999.0))
        return candidates[0]

    def dispatch_speech(self, worker_id: str, payload: dict[str, Any], out_wav_path: str, retries: int = 1) -> dict[str, Any]:
        node = self._select_node(worker_id)
        headers = {"Content-Type": "application/json"}
        if node.auth_token:
            headers["Authorization"] = f"Bearer {node.auth_token}"

        last_err: Optional[Exception] = None
        for attempt in range(retries + 1):
            try:
                t0 = time.perf_counter()
                req = urllib.request.Request(
                    f"{node.url}/v1/audio/speech",
                    data=json.dumps(payload).encode("utf-8"),
                    headers=headers,
                    method="POST",
                )
                with urllib.request.urlopen(req, timeout=180) as resp:
                    raw = resp.read()
                Path(out_wav_path).parent.mkdir(parents=True, exist_ok=True)
                Path(out_wav_path).write_bytes(raw)
                node.status = "online"
                node.last_error = ""
                node.last_seen_ts = time.time()
                self._save()
                return {
                    "wav_path": out_wav_path,
                    "bytes": len(raw),
                    "worker_id": node.id,
                    "worker_name": node.name,
                    "elapsed_s": round(time.perf_counter() - t0, 3),
                }
            except Exception as exc:
                last_err = exc
                node.status = "offline" if attempt == retries else "degraded"
                node.last_error = f"{type(exc).__name__}: {exc}"
                self._save()
        raise RuntimeError(f"Remote worker '{node.name}' failed: {last_err}")
