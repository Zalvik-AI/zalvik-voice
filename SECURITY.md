# Security Policy & Vulnerability Reporting

## Supported Versions

Only the current development branch (`main`) and tagged releases documented under `release/` receive active security patches.

## Reporting a Vulnerability

If you discover a vulnerability in Zalvik Voice (such as path traversal / zip-slip in backup/document extraction, authentication bypass in `backend/http_server.py`, workflow execution escaping `ALLOWED_STEPS`, unsafe model loading, or XSS/CSP issues in `web/`):

1. **Do NOT open a public GitHub issue with exploit details.**
2. Report privately to the maintainer contact or open a private GitHub Security Advisory once the public repository is live.
3. Include affected component, reproduction steps, and suggested patch if available.

## Built-In Security & Privacy Protections

- **No Cloud Phone-Home**: After initial weight download from Hugging Face, offline inference (`HF_HUB_OFFLINE=1`, `TRANSFORMERS_OFFLINE=1`) prevents unintended network egress.
- **Sealed Bundle Safety**: macOS launch passes `-B` and `PYTHONDONTWRITEBYTECODE=1` so `.pyc` files never invalidate `codesign` inside `.app/Contents/Resources/backend/`.
- **LAN HTTP Controls**: Optional Bearer authentication, configurable per-IP rate limiting (`ZALVIK_RATE_LIMIT_RPM`), 100 MB upload cap (`MAX_UPLOAD_BYTES`), and `X-Content-Type-Options: nosniff`.
- **Safe Extraction & Workflows**: `profile_backup.py` blocks path traversal on zip extraction; `workflows.py` restricts recipes strictly to `{"tts", "denoise", "fx", "export"}` with zero shell evaluation; `model_adapters.py` flags legacy `.pkl` / `.pickle` artifacts and refuses `trust_remote_code=True`.

For full architectural threat analysis, see [docs/SECURITY_THREAT_MODEL.md](./docs/SECURITY_THREAT_MODEL.md).
