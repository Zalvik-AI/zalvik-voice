# Zalvik Voice Roadmap

Milestone-based roadmap without fabricated calendar promises. Items are promoted to completed only after build and verification tests pass on target hardware.

---

## Completed Foundation (`v1.0.0`)

- Original Z-Waveform brand system and dark/light/system UI across 6 workspaces
- macOS Apple Silicon SwiftUI workstation (`.app` + signed `arm64` `.dmg`)
- OmniVoice 0.6B MLX Metal + KittenTTS Mini 0.8 (Apache-2.0) + Parakeet TDT v3 / Whisper / NLLB-200 backend
- Document-to-Audio importer (`.txt`, `.md`, `.docx`, `.epub`, `.pdf`), Hinglish & SSML normalization, Reference Clone QC scorer, STFT stem separation, and safe JSON workflows
- OpenAI-compatible REST HTTP server, Python & TypeScript SDKs, CLI, MCP server, and responsive Next.js PWA website
- iOS Simulator build verification & M5 16 GB reproducible benchmark suite

## Next Platform Validation Milestone

- Execute `.github/workflows/ci-windows.yml`, `ci-linux.yml`, `ci-android.yml`, and `ci-docker.yml` on native target runners
- Produce signed/checksummed release binaries for Windows (`.exe`), Linux (AppImage/`.deb`), Android (`.apk`), and CUDA/ROCm GPU Docker images
- Verify GPU memory scaling & throughput benchmarks on NVIDIA CUDA and Linux x86_64 hosts

## Future Audio Engine & Streaming Extensions

- Plug open-weight multilingual models into the `SpeechSynthesisAdapter` / `zalvik-future-slot` interface cleanly
- WebSocket chunked audio streaming across desktop, mobile LAN clients, and Web PWA
- Expanded test datasets and real-world acoustic quality regressions across noisy recordings
