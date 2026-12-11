"""Zero-dependency HTTP client for Zalvik Voice workstations and remote workers."""
from __future__ import annotations

import json
import mimetypes
import urllib.error
import urllib.request
import uuid
from pathlib import Path
from typing import Any, Optional


class ZalvikApiError(RuntimeError):
    """Raised when the Zalvik Voice REST API returns an HTTP error."""

    def __init__(self, status_code: int, detail: str):
        super().__init__(f"Zalvik API HTTP {status_code}: {detail}")
        self.status_code = status_code
        self.detail = detail


class ZalvikClient:
    """Synchronous OpenAI-compatible & native Zalvik Voice REST client."""

    def __init__(
        self,
        base_url: str = "http://127.0.0.1:8765",
        api_key: Optional[str] = None,
        timeout: float = 120.0,
    ):
        self.base_url = base_url.rstrip("/")
        self.api_key = (api_key or "").strip()
        self.timeout = timeout

    def _headers(self, extra: Optional[dict[str, str]] = None) -> dict[str, str]:
        h: dict[str, str] = {}
        if self.api_key:
            h["Authorization"] = f"Bearer {self.api_key}"
        if extra:
            h.update(extra)
        return h

    def _request_bytes(
        self,
        method: str,
        path: str,
        body: Optional[bytes] = None,
        headers: Optional[dict[str, str]] = None,
    ) -> bytes:
        req = urllib.request.Request(
            f"{self.base_url}{path}",
            data=body,
            headers=self._headers(headers),
            method=method,
        )
        try:
            with urllib.request.urlopen(req, timeout=self.timeout) as resp:
                return resp.read()
        except urllib.error.HTTPError as exc:
            detail = exc.read().decode("utf-8", errors="replace")
            raise ZalvikApiError(exc.code, detail) from exc

    def _request_json(
        self,
        method: str,
        path: str,
        payload: Optional[dict[str, Any]] = None,
    ) -> Any:
        raw = self._request_bytes(
            method,
            path,
            body=json.dumps(payload).encode("utf-8") if payload is not None else None,
            headers={"Content-Type": "application/json"} if payload is not None else None,
        )
        return json.loads(raw.decode("utf-8"))

    def health(self) -> dict[str, Any]:
        return self._request_json("GET", "/health")

    def models(self) -> list[dict[str, Any]]:
        return self._request_json("GET", "/v1/models").get("data", [])

    def voices(self) -> list[dict[str, Any]]:
        return self._request_json("GET", "/v1/voices").get("voices", [])

    def diagnostics(self) -> dict[str, Any]:
        return self._request_json("GET", "/v1/diagnostics")

    def devices(self) -> dict[str, Any]:
        return self._request_json("GET", "/v1/devices").get("devices", {})

    def tasks(self) -> list[dict[str, Any]]:
        return self._request_json("GET", "/v1/tasks").get("tasks", [])

    def speak(
        self,
        text: str,
        *,
        voice: str = "kitten:Jasper",
        model: str = "omnivoice-mlx",
        language: str = "None",
        speed: float = 1.0,
        num_steps: int = 32,
        fx_preset: Optional[str] = "studio_clean",
        response_format: str = "wav",
        out_path: Optional[str | Path] = None,
    ) -> bytes:
        data = self._request_bytes(
            "POST",
            "/v1/audio/speech",
            body=json.dumps(
                {
                    "model": model,
                    "input": text,
                    "voice": voice,
                    "language": language,
                    "speed": speed,
                    "num_steps": num_steps,
                    "fx_preset": fx_preset,
                    "response_format": response_format,
                }
            ).encode("utf-8"),
            headers={"Content-Type": "application/json"},
        )
        if out_path is not None:
            p = Path(out_path)
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(data)
        return data

    def _upload_multipart(
        self,
        path: str,
        file_path: str | Path,
        fields: Optional[dict[str, Any]] = None,
    ) -> bytes:
        fp = Path(file_path)
        boundary = f"----zalvik-{uuid.uuid4().hex}"
        parts: list[bytes] = []
        for k, v in (fields or {}).items():
            if v is None:
                continue
            parts.append(
                f"--{boundary}\r\nContent-Disposition: form-data; name=\"{k}\"\r\n\r\n{v}\r\n".encode("utf-8")
            )
        ctype = mimetypes.guess_type(fp.name)[0] or "application/octet-stream"
        parts.append(
            f"--{boundary}\r\nContent-Disposition: form-data; name=\"file\"; filename=\"{fp.name}\"\r\nContent-Type: {ctype}\r\n\r\n".encode("utf-8")
            + fp.read_bytes()
            + b"\r\n"
        )
        parts.append(f"--{boundary}--\r\n".encode("utf-8"))
        body = b"".join(parts)
        return self._request_bytes(
            "POST",
            path,
            body=body,
            headers={"Content-Type": f"multipart/form-data; boundary={boundary}"},
        )

    def transcribe(
        self,
        audio_path: str | Path,
        *,
        model: str = "sherpa-parakeet-v3",
        language: Optional[str] = None,
    ) -> dict[str, Any]:
        raw = self._upload_multipart(
            "/v1/audio/transcriptions",
            audio_path,
            {"model": model, "language": language},
        )
        return json.loads(raw.decode("utf-8"))

    def denoise(
        self,
        audio_path: str | Path,
        *,
        noise_floor_db: float = -26.0,
        highpass_hz: int = 85,
        out_path: Optional[str | Path] = None,
    ) -> bytes:
        raw = self._upload_multipart(
            "/v1/audio/denoise",
            audio_path,
            {"noise_floor_db": noise_floor_db, "highpass_hz": highpass_hz},
        )
        if out_path is not None:
            p = Path(out_path)
            p.parent.mkdir(parents=True, exist_ok=True)
            p.write_bytes(raw)
        return raw
