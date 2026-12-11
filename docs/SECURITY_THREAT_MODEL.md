# Security & Privacy Threat Model

## Assets & Trust Boundaries

1. **User Scripts, Reference Voice Samples & `.npz` Embeddings**: Stored locally in `~/Library/Application Support/ZalvikVoice/` (macOS) or configured `data_dir`. Must never be uploaded to third-party servers during offline inference.
2. **LAN HTTP REST Server (`backend/http_server.py`)**: Binds `127.0.0.1` by default; optional `0.0.0.0` binding requires explicit user toggle. When bound to LAN, optional Bearer token authentication is supported cleanly via FastAPI `Depends(require_token)`.
3. **Serialized Model Weights**: Pickle files (`.pkl`, `.pickle`) pose arbitrary code execution risk on deserialization. `model_adapters.check_safe_model_files()` flags pickle files, and `BaseModelAdapter.validate_safety()` refuses `trust_remote_code=True` by default.
4. **Archive & Document Parsing (`profile_backup.py`, `document_importer.py`)**: Defends against zip-slip path traversal (`..` / absolute member names rejected cleanly during extraction) and parses `.docx`/`.epub` XML text directly without executing embedded macros or scripts.
5. **Declarative Audio Pipelines (`workflows.py`)**: Strictly whitelists `{"tts", "denoise", "fx", "export"}` — any unknown/shell op raises `PermissionError` before touching disk.
6. **Code Signing Integrity (`WorkerClient.swift`)**: Spawns Python with `-B` and `PYTHONDONTWRITEBYTECODE=1` so runtime imports from `.app/Contents/Resources/backend/` never mutate the bundle or invalidate `codesign`.
7. **HTTP & Web Security**:
   - FastAPI enforces `ZALVIK_RATE_LIMIT_RPM` per-IP sliding window (`HTTP 429`), 100 MB upload guard (`HTTP 413`), and `X-Content-Type-Options: nosniff`.
   - Web deployment (`web/vercel.json`) enforces `Content-Security-Policy`, `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Referrer-Policy`, and `Permissions-Policy`.

## Ethical Voice Cloning Boundaries

- `VoicesView.swift` blocks encoding custom `.npz` voice clone prompts unless the user checks explicit speaker-consent confirmation.
- Generated web showcase audio samples are clearly labeled as AI-synthesized using open-weight presets/Voice Design with zero unauthorized real-person impersonation.
