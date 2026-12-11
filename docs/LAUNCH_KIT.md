# Open-Source Launch Kit (Prepared Locally — Do Not Publish Without Owner Approval)

This document prepares verified, factual messaging for when the project owner decides to publish the GitHub repository or announce Zalvik Voice v1.0.0. All figures reflect measured host results on `2026-12-07`.

---

## Verified Key Facts

- **Name & License**: Zalvik Voice v1.0.0 · GNU AGPL-3.0 (original app & orchestration), upstream model weights retain original licenses (`Apache-2.0`, `MIT`, `CC-BY-4.0`, `CC-BY-NC`).
- **Website & PWA**: `https://zalvik-voice.vercel.app`
- **Verified Apple M5 16 GB Throughput**:
  - OmniVoice 0.6B Cloning (`MLX bf16`, 16 steps): `2.01x` realtime (`3.958s` for `7.96s` clip)
  - KittenTTS Mini 0.8 (`ONNX CPU`, `Apache-2.0`): `1.28x` realtime (`6.246s` for `7.98s` clip)
  - Parakeet TDT v3 (`Sherpa-ONNX INT8`): `1.25x` realtime transcription
  - `FFmpeg afftdn` noise removal (`0.349s`) & SciPy STFT vocal stem separation (`1.293s`)
- **Verified macOS `arm64` DMG SHA-256**:
  `559ddb8ae2333c63c6022389222acd588c022aaa6e15ba43d1ac9963a850b596`

## Honest Scope Notice for Public Notes

Always clarify alongside release notes:
- Verified directly on macOS `arm64` host: macOS SwiftUI app/DMG, Python backend + REST API + SDKs/CLI (12/12 unit/e2e tests), TypeScript SDK typecheck, iOS Simulator build, and Next.js PWA website.
- Authored with CI definitions awaiting target runners for release binaries: Windows EXE/Inno Setup, Linux AppImage/DEB/Flatpak, Android Compose APK, and CPU/CUDA/ROCm Docker images.
