# Zalvik Voice Architecture

## High-Level System Design

Zalvik Voice is architected cleanly around a local-first workstation boundary separating UI surfaces from Python audio/ML orchestration:

1. **Native Desktop UI (`Sources/ZalvikVoice/`)** — Swift 6 / SwiftUI workstation for macOS `arm64`:
   - `ZalvikTheme.swift` + `ThemeComponents.swift`: Strict Dark (`#0B1120` / `#2DD4BF`), Light (`#F8FAFC` / `#0F766E`), and automatic system palette tokens.
   - 6 focused workspaces: `HomeView`, `StudioView` / `VoicesView` / `GalleryView` / `AudiobookView` (Create), `TranscribeDubView` / `DictationView` / `ToolsView` (Audio & Video), `HistoryView` / `ProjectsView` (Library), `ServerApiView` (Infrastructure), and `SettingsView` (Settings).
   - `WorkerClient.swift`: Launches Python with `-B` and `PYTHONDONTWRITEBYTECODE=1` + offline Hugging Face flags (`HF_HUB_OFFLINE=1`, `TRANSFORMERS_OFFLINE=1`) over newline-delimited JSON pipes so signed app bundles remain unmodified at runtime.

2. **Cross-Platform Client Surfaces (`platforms/` & `web/`)**:
   - `platforms/ios/ZalvikVoiceiOS/`: Native SwiftUI iPhone/iPad companion compiled in iOS Simulator; pairs with desktop/server REST endpoints.
   - `platforms/android/`: Kotlin Jetpack Compose Material 3 mobile client source + Z-Waveform adaptive icons (awaits Android SDK/Gradle runner).
   - `web/`: Next.js 15 App Router showcase + offline-capable PWA Workstation (`WebWorkstationClient.tsx` + `public/sw.js`).

3. **Inference, DSP & Workflow Backend (`backend/`)**:
   - `worker.py`: Central JSON-RPC/NDJSON dispatcher, job cancellation (`threading.Event`), serialization lock (`synth_api_lock`), standby memory watchdog, and remote worker routing.
   - `model_adapters.py`: Pluggable `BaseModelAdapter`, `SpeechSynthesisAdapter`, `OmniVoiceMLXAdapter`, `KittenTTSAdapter`, and reserved `zalvik-future-slot` catalog entry plus legacy `.pkl`/`.pickle` file audit (`check_safe_model_files`).
   - `tts_mlx.py` & `tts_kitten.py`: Apple Metal MLX OmniVoice 0.6B (`bfloat16`/`float16`/`float32`) and CPU ONNX KittenTTS Mini 0.8.
   - `asr_engine.py` & `translate_engine.py`: Sherpa-ONNX (Parakeet TDT v3, Whisper Tiny), Faster-Whisper Large-v3, and subprocess-isolated NLLB-200 600M translation.
   - `audio_fx.py`: FFmpeg `afftdn` noise removal, SciPy STFT vocal/accompaniment stem separation, studio EQ/compression presets, clip editing, multi-track mixing, and objective 0–100 `score_reference_quality`.
   - `hinglish_ssml.py` & `document_importer.py`: SSML subset parser (`<speak>`, `<break>`, `<prosody>`, `<say-as>`), English/Hindi/Hinglish detector, and chapter extraction for `.txt`, `.md`, `.docx`, `.epub`, `.pdf`.
   - `workflows.py`: Whitelisted declarative JSON pipelines (`{"tts", "denoise", "fx", "export"}` only).
   - `profile_backup.py`: Zip-slip guarded voice profile `.zip` & full workspace backup archival.
   - `http_server.py` & `worker_node.py`: FastAPI + Uvicorn server exposing OpenAI-compatible and native Zalvik Voice endpoints with optional Bearer auth, per-IP rate limiting, and 100 MB upload caps.
   - `mcp_server.py`: Stdio Model Context Protocol server for IDE/agent automation.
