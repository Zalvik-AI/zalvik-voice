# Changelog

## [1.0.0] - 2026-12-07

### Added
- **Original Identity & Design Tokens**: Complete Z-Waveform brand system across SVG, multi-size PNGs, macOS `.icns`, Windows `.ico`, Linux desktop icons, Android adaptive drawables/mipmaps, iOS `AppIcon.appiconset`, installer banners, and OG social cards (`assets/branding/`).
- **Unified macOS Apple Silicon Workstation (`Sources/ZalvikVoice/`)**: 6 clean workspaces (`Home`, `Create`, `Audio and video`, `Library`, `Infrastructure`, `Settings`), Dark/Light/System adaptive theme engine, segmented layout fixes, expanded chapter title field, and signed DMG installer (`Zalvik-Voice-1.0.0-arm64.dmg`).
- **Backend & Audio Intelligence (`backend/`)**:
  - `model_adapters.py` (`AdapterRegistry`, `OmniVoiceMLXAdapter`, `KittenTTSAdapter`, reserved `zalvik-future-slot`, and pickle file safety scanner).
  - `hinglish_ssml.py` (`<speak>`, `<break>`, `<prosody>`, `<say-as>`, English/Hindi/Hinglish code-switch script normalization).
  - `document_importer.py` (`.txt`, `.md`, `.docx`, `.epub`, `.pdf` chapter extraction wired into `AudiobookView` and REST `/v1/documents/extract`).
  - `score_reference_quality` in `audio_fx.py` (objective 0–100 SNR/clipping reference scorer wired into `VoicesView` and `/v1/audio/quality`).
  - `workflows.py` declarative safe pipeline runner (`tts`, `denoise`, `fx`, `export` with shell execution blocked).
  - `http_server.py` Bearer auth, `ZALVIK_RATE_LIMIT_RPM` limiter, 100 MB upload guard, and `X-Content-Type-Options: nosniff`.
- **Developer Ecosystem**: Zero-dependency Python SDK (`packages/sdk/python/`), TypeScript SDK (`packages/sdk/js/`), CLI (`scripts/zalvik_cli.py`), and stdio MCP bindings (`backend/mcp_server.py`).
- **Website & Browser PWA (`web/`)**: Multi-page Next.js App Router site (`/`, `/workstation`, `/downloads`, `/models`, `/docs`, `/benchmarks`, `/community`), 5 real offline M5 showcase audio demos, real M5 benchmark tables, JSON-LD SEO schema, and strict CSP/security headers in `vercel.json`.
- **Cross-Platform Source & CI**: iOS Simulator verified build (`platforms/ios/`), Android Compose app (`platforms/android/`), Windows packaging (`platforms/windows/`), Linux AppImage/DEB/Flatpak (`platforms/linux/`), CPU/CUDA/ROCm Dockerfiles (`docker/`), and `.github/workflows/`.

### Fixed
- Resolved segmented `Picker` vertical `"Mode"` wrapping bug and narrow chapter title clipping in macOS UI.
- Preserved `.app` bundle `codesign` integrity after runtime launch via `-B` and `PYTHONDONTWRITEBYTECODE=1` in `WorkerClient.swift`.
- Replaced legacy non-AGPL license headers/notices with unified **GNU AGPL-3.0** + accurate third-party weight attributions.
