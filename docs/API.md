# REST API, SDKs, CLI & MCP Reference

## Starting the HTTP Engine

Start via **Infrastructure -> Local API** inside the macOS workstation, or headlessly from a shell:

```bash
python3 backend/worker_node.py --host 127.0.0.1 --port 8765
```

Configure optional authentication and rate limits:
- **Bearer Auth**: Set `auth_token` when starting the server or via `ZALVIK_LAN_TOKEN`. Pass `Authorization: Bearer <TOKEN>`.
- **Rate Limiter**: `ZALVIK_RATE_LIMIT_RPM` (default `120` requests/min per client IP across `/v1/*`). Exceeding returns `HTTP 429`.
- **Upload Guard**: `MAX_UPLOAD_BYTES = 100 MB`; oversized uploads return `HTTP 413`.
- **Response Hardening**: `X-Content-Type-Options: nosniff` included on every HTTP response.

---

## Core REST Endpoints (`backend/http_server.py`)

| Method & Path | Purpose |
|---|---|
| `GET /` | Self-hosted LAN Engine Companion HTML UI |
| `GET /health` | Liveness, active device, RAM (GB), and `auth_required` flag |
| `GET /v1/models` | List ready locally cached TTS & ASR models |
| `GET /v1/adapters` | Adapter catalog (`omnivoice-mlx`, `kitten-tts-mini`, reserved `zalvik-future-slot`) |
| `GET /v1/voices` | KittenTTS presets, Voice Design presets, and local cloned profiles |
| `GET /v1/diagnostics` | Full hardware/runtime/package/model inspection |
| `GET /v1/devices` & `GET /v1/tasks` | Compute device capabilities and task queue history |
| `POST /v1/audio/speech` | OpenAI-compatible synthesis + SSML/Hinglish preprocessing (`wav`/`mp3`/`m4a`/`flac`) |
| `POST /v1/audio/transcriptions` | Multipart ASR transcription with SRT/VTT outputs |
| `POST /v1/audio/denoise` | Multipart FFmpeg spectral noise removal |
| `POST /v1/audio/edit` & `POST /v1/audio/stems` | Multipart clip editing and ZIP vocal/music stems |
| `POST /v1/audio/quality` | Multipart reference clone QC scorer (`quality_score`, `grade`, `estimated_snr_db`) |
| `POST /v1/documents/extract` | Extract chapters from uploaded `.txt`, `.md`, `.docx`, `.epub`, `.pdf` |

---

## Python SDK (`packages/sdk/python/`)

Zero third-party dependencies (`urllib.request`, `json`, `pathlib`):

```python
from zalvik_voice import ZalvikClient

client = ZalvikClient(base_url="http://127.0.0.1:8765", api_key="your-token")
print(client.health())
client.speak("Offline speech synthesis ready.", voice="kitten:Jasper", out_path="out.wav")
transcript = client.transcribe("recording.wav")
denoised_bytes = client.denoise("noisy.wav", noise_floor_db=-26.0, out_path="clean.wav")
```

## TypeScript SDK (`packages/sdk/js/`)

Verified clean with `tsc -p packages/sdk/js/tsconfig.json --noEmit`:

```ts
import { ZalvikClient } from "./packages/sdk/js/src/index";

const client = new ZalvikClient({ baseUrl: "http://127.0.0.1:8765", apiKey: "your-token" });
const wavBuffer = await client.speak({ text: "Hello from TypeScript", voice: "kitten:Jasper" });
```

## CLI (`scripts/zalvik_cli.py`) & MCP (`backend/mcp_server.py`)

```bash
python3 scripts/zalvik_cli.py --url http://127.0.0.1:8765 health
python3 scripts/zalvik_cli.py speak "Render local WAV." -v kitten:Jasper -o clip.wav
python3 scripts/zalvik_cli.py transcribe clip.wav
python3 scripts/zalvik_cli.py denoise noisy.wav -o clean.wav
```
