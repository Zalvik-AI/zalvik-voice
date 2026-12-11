# Installation & Cross-Platform Build Guides

## 1. macOS Apple Silicon (Verified Host Build)

Requirements: macOS 14.0+ (`arm64`), Xcode Command Line Tools (`swift`), Python 3.11 virtual environment with `backend/requirements.txt`, and `ffmpeg`.

```bash
bash ./scripts/build_app.sh
bash ./scripts/package_dmg.sh
shasum -a 256 dist/Zalvik-Voice-1.0.0-arm64.dmg
codesign --verify --deep --strict "dist/Zalvik Voice.app"
```

Current locally built DMG SHA-256 (`1.0.0`):
`2069944f04e0fecd57cce6e3b27e2f81e7d21d412671819b76e17c8ca1a230e5`

## 2. iOS & iPadOS Companion (Verified Simulator Build)

Open `platforms/ios/ZalvikVoiceiOS/ZalvikVoiceiOS.xcodeproj` in Xcode 16+ or build via CLI:

```bash
xcodebuild -project platforms/ios/ZalvikVoiceiOS/ZalvikVoiceiOS.xcodeproj \
  -scheme ZalvikVoiceiOS -configuration Debug -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

## 3. Browser PWA (`web/`)

Run locally (`npm run dev`) or deploy statically/SSR on Node 22+:

```bash
cd web && npm install && npm run build
```

Pair with your desktop/server backend under `Infrastructure -> Local API`.

## 4. Windows, Linux, Android & Docker (Source + CI Configured — Requires Target Host/Runners)

- **Windows 11**: `platforms/windows/launch_windows.ps1`, `platforms/windows/zalvik-voice.spec`, `platforms/windows/installer.iss`, CI workflow `.github/workflows/ci-windows.yml`.
- **Linux**: `platforms/linux/audio_check.sh`, `build_deb.sh`, `AppImageBuilder.yml`, `com.zalvik.voice.yml`, CI workflow `.github/workflows/ci-linux.yml`.
- **Android**: Kotlin Jetpack Compose Material 3 project under `platforms/android/`, CI workflow `.github/workflows/ci-android.yml`.
- **Docker**: `docker/Dockerfile.cpu`, `docker/Dockerfile.cuda`, `docker/Dockerfile.rocm`, and `docker/docker-compose.yml` (`docker/README.md`).
