<div align="center">

<img src="./assets/branding/social/github-banner.png" alt="Zalvik Voice — Local-First AI Audio Workstation" width="100%" />

# Zalvik Voice

**Your voice. Your device. Your creative freedom.**

*An open-source, local-first AI audio ecosystem for neural speech synthesis, authorized voice cloning, multi-speaker audiobooks, transcription, vocal stem separation, noise removal, and offline video dubbing.*

[![License: AGPL-3.0](https://img.shields.io/badge/License-GNU_AGPL--3.0-2DD4BF?style=for-the-badge)](./LICENSE)
[![macOS Apple Silicon](https://img.shields.io/badge/macOS-Apple%20Silicon%20arm64-0F172A?style=for-the-badge&logo=apple)](./docs/INSTALL.md)
[![Live Showcase & PWA](https://img.shields.io/badge/Web_PWA-zalvik--voice.vercel.app-0F766E?style=for-the-badge)](https://zalvik-voice.vercel.app)

[Website & Audio Demos](https://zalvik-voice.vercel.app) · [Downloads](https://zalvik-voice.vercel.app/downloads) · [Model Catalog](https://zalvik-voice.vercel.app/models) · [Architecture](./docs/ARCHITECTURE.md) · [REST API & SDKs](./docs/API.md) · [Benchmarks](./docs/BENCHMARKS.md)

</div>

---

## Developer preview

Try the [browser workstation](https://zalvik-voice.vercel.app/workstation). Live generation in the web workstation requires a configured local engine. The macOS build targets Apple Silicon on macOS 14 or later and uses an ad-hoc signature without notarization. Python 3.11 or later, FFmpeg and selected model files must be provisioned separately. See [release preparation and platform status](./docs/RELEASE.md).

## Quick Navigation

- [Why Zalvik Voice?](#why-zalvik-voice)
- [Visual Workstation Showcase](#visual-workstation-showcase)
- [System Architecture](#system-architecture)
- [Six Unified Workspaces](#six-unified-workspaces)
- [Reproducible Apple Silicon M5 Benchmarks](#reproducible-apple-silicon-m5-benchmarks)
- [Open-Weight Model & License Matrix](#open-weight-model--license-matrix)
- [Cross-Platform Support Status (Verified vs Source/CI)](#cross-platform-support-status-verified-vs-sourceci)
- [Installation, Build & Verification](#installation-build--verification)
- [Developer Ecosystem (REST API, CLI, Python/TS SDKs, MCP)](#developer-ecosystem-rest-api-cli-pythonts-sdks-mcp)
- [Security, Ethical Cloning & Licensing](#security-ethical-cloning--licensing)

---

## Why Zalvik Voice?

Zalvik Voice replaces metered cloud TTS portals and proprietary paywalls with a unified local workstation running directly on Apple Silicon GPUs and local CPUs:

- **100% Local-First Execution**: Once Hugging Face weights are downloaded locally (`HF_HUB_OFFLINE=1` & `TRANSFORMERS_OFFLINE=1`), every generation, clone, transcript, noise pass, stem split, and dub executes offline with **0 bytes uploaded**.
- **Zero Artificial Quotas or Accounts**: No logins, no character credits, no telemetry pixels, and no locked tiers.
- **Commercial-Safe Choice Built In**: Switch seamlessly between Apache-2.0 (`KittenTTS Mini 0.8`), MIT (`Whisper` / `Faster-Whisper`), CC-BY-4.0 (`Parakeet TDT v3`), and non-commercial research weights (`OmniVoice 0.6B` / `NLLB-200`) with upfront license badges.
- **First-Class Hinglish, Hindi & Bilingual SSML**: Select `Hinglish` directly in the macOS Studio, Web PWA, LAN Companion, REST (`"language": "hinglish"`), CLI, or SDKs. Mixed Devanagari + Latin text resolves automatically to bilingual code-switching, Romanized Hinglish routes to `hi`, and safe SSML tags (`<speak>`, `<break>`, `<prosody>`, `<say-as>`) normalize punctuation and numbers before synthesis.

---

## Visual Workstation Showcase

Built from scratch in Swift 6 / SwiftUI around Zalvik's original `#0B1120` Dark / `#F8FAFC` Light design system and Z-Waveform brand identity:

| Home (Dark · `#0B1120`) | Home (Light · `#F8FAFC`) |
| :---: | :---: |
| ![Zalvik Voice Home Dark](./web/public/screenshots/macos-home-dark.png) | ![Zalvik Voice Home Light](./web/public/screenshots/macos-home-light.png) |
| **Create Studio (`#2DD4BF` Accent)** | **Audio & Video (Dubbing, Stems & FX)** |
| ![Zalvik Voice Create Studio](./web/public/screenshots/macos-create-dark.png) | ![Zalvik Voice Audio and Video](./web/public/screenshots/macos-dub-dark.png) |

---

## System Architecture

```mermaid
flowchart LR
    subgraph Clients["Client Surfaces"]
        MAC["macOS SwiftUI App (arm64)"]
        IOS["iOS / iPadOS App (Simulator Verified)"]
        PWA["Next.js Web PWA & LAN Companion"]
        DEV["Python SDK · TS SDK · CLI · MCP"]
    end

    subgraph Runtime["Local Orchestration & API"]
        IPC["WorkerClient (-B / PYTHONDONTWRITEBYTECODE=1)"]
        HTTP["FastAPI LocalHttpServer (:8765 / Bearer Auth / 429 RL)"]
        WRK["worker.py Dispatcher & Remote Worker Registry"]
    end

    subgraph Engines["Offline ML & Audio DSP"]
        OMNI["OmniVoice 0.6B (Apple MLX bf16)"]
        KITTEN["KittenTTS Mini 0.8 (Apache-2.0 ONNX)"]
        ASR["Parakeet TDT v3 / Faster-Whisper"]
        NLLB["NLLB-200 Subprocess Translator"]
        DSP["FFmpeg afftdn / Export + SciPy STFT Stems"]
    end

    MAC --> IPC --> WRK
    IOS --> HTTP
    PWA --> HTTP
    DEV --> HTTP
    HTTP --> WRK
    WRK --> OMNI
    WRK --> KITTEN
    WRK --> ASR
    WRK --> NLLB
    WRK --> DSP
```

---

## Six Unified Workspaces

| Workspace | Implemented Capabilities | Core Source Files |
|---|---|---|
| **Home** | Active project summary, quick speech synthesizer, model readiness, worker RSS/MLX memory telemetry, recent takes | [HomeView.swift](Sources/ZalvikVoice/Views/HomeView.swift) |
| **Create** | Single & `[Speaker]: text` multi-speaker dialogue, `Hinglish Creator` persona, Hinglish/SSML preprocessing, authorized zero-shot cloning (`.npz`) with `EN`/`HI`/`Hinglish` calibration prompts, Reference Clone QC Scorer (`0–100`), 17 Gallery presets (including `Ria · Hinglish Code-Switch`), Document-to-Audio importer (`.txt`, `.md`, `.docx`, `.epub`, `.pdf`) & chapter stitching | [StudioView.swift](Sources/ZalvikVoice/Views/StudioView.swift), [VoicesView.swift](Sources/ZalvikVoice/Views/VoicesView.swift), [GalleryView.swift](Sources/ZalvikVoice/Views/GalleryView.swift), [AudiobookView.swift](Sources/ZalvikVoice/Views/AudiobookView.swift) |
| **Audio and video** | Offline NLLB-200 dubbing (including Hinglish source mapping), Faster-Whisper auto code-switch ASR (`language="hinglish"`), editable `.srt`/`.vtt` timeline, batch dubbing queue, live mic dictation, ASR→TTS voice conversion, FFmpeg `afftdn` denoising, SciPy STFT vocal/accompaniment stems, non-destructive clip editor + undo/redo, multi-track mixer, watch folder monitor | [TranscribeDubView.swift](Sources/ZalvikVoice/Views/TranscribeDubView.swift), [DictationView.swift](Sources/ZalvikVoice/Views/DictationView.swift), [ToolsView.swift](Sources/ZalvikVoice/Views/ToolsView.swift) |
| **Library** | Local generated take browser (`WAV/MP3/M4A/FLAC`), projects manager, starter templates, pronunciation dictionary rules, portable zip-slip-safe `.zalvikvoice.zip` & `.zalvikbackup.zip` archives | [HistoryView.swift](Sources/ZalvikVoice/Views/HistoryView.swift), [ProjectsView.swift](Sources/ZalvikVoice/Views/ProjectsView.swift), [profile_backup.py](backend/profile_backup.py) |
| **Infrastructure** | OpenAI-compatible HTTP REST server (`/v1/audio/*`, `/v1/adapters`, `/v1/documents/extract`), LAN Wi-Fi QR pairing, model cache downloader & disk pruning, remote worker node registry, stdio MCP snippet generator | [ServerApiView.swift](Sources/ZalvikVoice/Views/ServerApiView.swift), [http_server.py](backend/http_server.py) |
| **Settings** | Dark (`#0B1120`) / Light (`#F8FAFC`) / System Auto themes, accessibility text scaling & high contrast, MLX precision (`bfloat16`/`float16`/`float32`), 16 GB standby unload, optional webhooks, DMG updater, GNU AGPL-3.0 viewer | [SettingsView.swift](Sources/ZalvikVoice/Views/SettingsView.swift), [ZalvikTheme.swift](Sources/ZalvikVoice/Models/ZalvikTheme.swift) |

---

## Reproducible Apple Silicon M5 Benchmarks

Measured directly on **Apple M5 · 10 CPU cores · 16.0 GB Unified RAM · macOS Darwin `arm64`** via [`scripts/benchmark_m5.py`](./scripts/benchmark_m5.py) (raw report in [`benchmarks/m5_16gb_results.json`](./benchmarks/m5_16gb_results.json)):

| Workload | Cold Load (s) | Execution Time (s) | Audio Output (s) | Measured Speed | Memory Readout |
|---|---:|---:|---:|---:|---|
| **KittenTTS Mini 0.8 (ONNX CPU)** | `4.032` | `6.246` | `7.98` | **`1.28x RT`** | `541.4 MB` RSS |
| **OmniVoice 0.6B Cloning (MLX `bf16`, 16 steps)** | `12.958` | `3.958` | `7.96` | **`2.01x RT`** | `3747.7 MB` MLX peak / `287.8 MB` RSS (`1277.0 MB` peak) |
| **OmniVoice Long Stability (5 chunks, ~700 chars)** | Warm | `18.132` | `44.64` | **`2.46x RT`** | `1536.7 MB` RSS peak / `3912.9 MB` MLX peak |
| **Parakeet TDT 0.6B v3 INT8 ASR** | — | `6.376` | `7.96` | **`1.25x RT`** | Offline INT8 ONNX |
| **Noise Removal (`FFmpeg afftdn`)** | — | `0.349` | `7.96` | `22.8x` real-time | Subprocess FFmpeg |
| **Stem Separation (SciPy STFT)** | — | `1.293` | `7.96` | `6.16x` real-time | In-process SciPy |

- **macOS `.app` Cold Launch**: `0.169s` (`134 MB` UI RSS, `0.0%` idle CPU); backend `worker.py` startup verified across 5 consecutive cold starts in `0.985s – 1.591s`.
- **VRAM / Memory Cleanup**: Calling `unload_tts` drops active MLX GPU memory from `1869.0 MB` to `0.1 MB`.

---

## Open-Weight Model & License Matrix

Original application source, UI, SDKs, CLI, and server code are licensed under **GNU AGPL-3.0**. Pre-trained model weights retain their original upstream licenses ([NOTICE](./NOTICE) · [THIRD_PARTY_NOTICES.md](./THIRD_PARTY_NOTICES.md)):

| Model ID | Upstream Repo | Engine / Precision | Approx Disk | Commercial Use | Upstream License |
|---|---|---|---:|---|---|
| `omnivoice-mlx` | `k2-fsa/OmniVoice` | MLX Metal (`bf16`/`fp16`/`fp32`) | `3,116 MB` | **No** | Code: Apache-2.0 / MIT; Weights: **CC-BY-NC** + Boson Higgs Audio 2 Community License |
| `kitten-tts-mini` | `KittenML/kitten-tts-mini-0.8` | ONNX Runtime CPU | `78 MB` | **Yes** | **Apache-2.0** |
| `sherpa-parakeet-v3` | `csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8` | Sherpa-ONNX INT8 | `640 MB` | **Yes** | **CC-BY-4.0 / Apache-2.0** |
| `sherpa-whisper-tiny` | `csukuangfj/sherpa-onnx-whisper-tiny` | Sherpa-ONNX INT8 | `245 MB` | **Yes** | **MIT / Apache-2.0** |
| `faster-whisper-large-v3` | `Systran/faster-whisper-large-v3` | CTranslate2 (isolated subprocess) | `3,090 MB` | **Yes** | **MIT** |
| `nllb-200-distilled-600m` | `facebook/nllb-200-distilled-600M` | Transformers (isolated subprocess) | `~2,400 MB` | **No** | **CC-BY-NC-4.0** |
| `zalvik-future-slot` | Reserved (`model_adapters.py`) | `SpeechSynthesisAdapter` contract | `0 B` | Reserved | Planned adapter interface only (no weights trained/released) |

---

## Cross-Platform Support Status (Verified vs Source/CI)

| Target | Location | Verification State | Important Runtime Notes |
|---|---|---|---|
| **macOS Apple Silicon (`arm64`)** | `Package.swift`, `Sources/ZalvikVoice/` | **Verified on M5 Host** (`Zalvik Voice.app` + `arm64` DMG) | Ad-hoc signed (`codesign --verify` valid post-launch); requires local Python `3.11` `.venv` (`scripts/setup_runtime.sh`) + `ffmpeg` |
| **Python Backend & HTTP REST** | `backend/` | **Verified on macOS (`12/12` unittest)** | Currently imports `mlx` on Apple Silicon; lazy CPU/CUDA fallback needed before non-macOS execution |
| **Website & Browser PWA** | `web/` | **Verified & Live (`zalvik-voice.vercel.app`)** | `12/12` Next.js 15 routes + CSP headers; LAN HTTP companion subject to HTTPS mixed-content policy unless localhost/TLS |
| **iOS & iPadOS App** | `platforms/ios/ZalvikVoiceiOS/` | **Compiled in iOS Simulator** | `xcodebuild -sdk iphonesimulator` succeeds; uses Apple `AVSpeechSynthesizer` offline or LAN pairing (untested on physical iOS) |
| **SDKs & CLI** | `packages/sdk/`, `scripts/zalvik_cli.py` | **CLI & Python SDK Verified; TS Typechecked** | JS SDK `dist/` requires `tsc` build |
| **Windows / Linux / Android / Docker** | `platforms/{windows,linux,android}/`, `docker/` | **Source & CI Ready (Experimental / Unbuilt)** | Not built or executed on this macOS host; Windows/Linux/Docker require removing top-level `import mlx` in `tts_mlx.py`; Android requires Gradle wrapper & `android.useAndroidX=true` |

---

## Installation, Build & Verification

### 1. Provision Python Runtime & Dependencies (macOS Apple Silicon)

```bash
# Requires Homebrew ffmpeg & Python 3.11+ (uv optional)
brew install ffmpeg
bash ./scripts/setup_runtime.sh
```

### 2. Build an ad-hoc signed macOS app and DMG

```bash
bash ./scripts/build_app.sh
bash ./scripts/package_dmg.sh
shasum -a 256 dist/Zalvik-Voice-1.0.0-arm64.dmg
codesign --verify --deep --strict "dist/Zalvik Voice.app"
```

### 3. Run Verification Suites & License Audit

```bash
# Verify AGPL-3.0 compliance, brand originality, and regenerate SBOM.json
python3 scripts/license_audit.py

# Run 12 backend unit & end-to-end API tests
python3 -m unittest backend/tests/test_ecosystem_modules.py backend/tests/test_backend_phase2_phase4.py -v

# Typecheck TypeScript SDK
./web/node_modules/.bin/tsc -p packages/sdk/js/tsconfig.json --noEmit

# Build Website & Browser PWA locally
cd web && npm ci && npm run build
```

---

## Developer Ecosystem (REST API, CLI, Python/TS SDKs, MCP)

### Standalone Headless Worker / REST Server

```bash
python3 -B backend/worker_node.py --host 127.0.0.1 --port 8765
```

Supports OpenAI-compatible `POST /v1/audio/speech` (with `"language": "hinglish"` auto-switching + SSML normalizer), `/v1/audio/transcriptions`, `/v1/audio/denoise`, `/v1/audio/edit`, `/v1/audio/stems`, `/v1/audio/quality`, `/v1/documents/extract`, `/v1/adapters`, `/v1/diagnostics`, configurable `ZALVIK_RATE_LIMIT_RPM`, Bearer auth, `100 MB` upload guard, and `X-Content-Type-Options: nosniff`.

### Official CLI & Python SDK (`packages/sdk/python/`)

```bash
# Editable install (exposes zalvik-voice-cli)
pip install -e packages/sdk/python

zalvik-voice-cli --url http://127.0.0.1:8765 speak "<speak>Namaste!<break time='350ms'/> Status <say-as interpret-as='digits'>200</say-as>.</speak>" -v kitten:Jasper -o out.mp3 --format mp3
```

```python
from zalvik_voice import ZalvikClient

client = ZalvikClient("http://127.0.0.1:8765")
client.speak("Private workstation narration.", voice="kitten:Jasper", out_path="speech.wav")
text = client.transcribe("meeting.wav")["text"]
```

### TypeScript SDK (`packages/sdk/js/`)

```ts
import { ZalvikClient } from "./packages/sdk/js/src/index";

const client = new ZalvikClient({ baseUrl: "http://127.0.0.1:8765" });
const wavBytes = await client.speak("Zero-cloud workstation speech.", { voice: "kitten:Jasper" });
```

### Stdio MCP Server (`backend/mcp_server.py`)

```json
{
  "mcpServers": {
    "zalvik-voice": {
      "command": "python3",
      "args": ["/path/to/zalvik-voice/backend/mcp_server.py"],
      "env": {
        "ZALVIK_VOICE_URL": "http://127.0.0.1:8765"
      }
    }
  }
}
```

---

## Security, Ethical Cloning & Licensing

- **Security & Threat Model**: See [SECURITY.md](./SECURITY.md) & [docs/SECURITY_THREAT_MODEL.md](./docs/SECURITY_THREAT_MODEL.md) covering zip-slip safe `.zip` archives, strict declarative workflow whitelisting (`{"tts", "denoise", "fx", "export"}`), legacy `.pkl`/`.pickle` model file alerts, and sealed `.app` bundle execution via `-B` / `PYTHONDONTWRITEBYTECODE=1`.
- **Ethical Cloning**: Voice cloning explicitly requires speaker permission confirmation prior to generating local `.npz` acoustic prompts.
- **Documentation & Governance**: [CONTRIBUTING.md](./CONTRIBUTING.md) · [CODE_OF_CONDUCT.md](./CODE_OF_CONDUCT.md) · [GOVERNANCE.md](./GOVERNANCE.md) · [CHANGELOG.md](./CHANGELOG.md) · [ROADMAP.md](./ROADMAP.md) · [SUPPORT.md](./SUPPORT.md) · [CITATION.cff](./CITATION.cff).
