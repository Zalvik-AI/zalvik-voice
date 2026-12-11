#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/Zalvik Voice.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"

echo "==> Building Zalvik Voice (release arm64)..."
cd "$ROOT_DIR"
swift build -c release --arch arm64
BIN_PATH="$(swift build -c release --arch arm64 --show-bin-path)/ZalvikVoice"
if [[ ! -x "$BIN_PATH" ]]; then
  echo "ERROR: Compiled binary not found at $BIN_PATH" >&2
  exit 1
fi

TMP_ICON_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_ICON_DIR"' EXIT

if [[ -f "$ROOT_DIR/assets/branding/macos/AppIcon.icns" ]]; then
  echo "==> Using master Z-waveform AppIcon.icns from assets/branding..."
  cp "$ROOT_DIR/assets/branding/macos/AppIcon.icns" "$TMP_ICON_DIR/AppIcon.icns"
else
  echo "==> Generating AppIcon.icns..."
  ICONSET="$TMP_ICON_DIR/AppIcon.iconset"
  mkdir -p "$ICONSET"
  BASE_PNG="$TMP_ICON_DIR/icon_1024.png"
  swift "$ROOT_DIR/scripts/make_icon.swift" "$BASE_PNG" dark 1024
  for sz in 16 32 128 256 512; do
    sips -z "$sz" "$sz" "$BASE_PNG" --out "$ICONSET/icon_${sz}x${sz}.png" >/dev/null
    sz2=$((sz * 2))
    sips -z "$sz2" "$sz2" "$BASE_PNG" --out "$ICONSET/icon_${sz}x${sz}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$TMP_ICON_DIR/AppIcon.icns"
fi

echo "==> Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR/backend" "$RESOURCES_DIR/branding"
cp "$BIN_PATH" "$MACOS_DIR/ZalvikVoice"
cp "$TMP_ICON_DIR/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
cp "$ROOT_DIR"/backend/*.py "$RESOURCES_DIR/backend/"
[[ -f "$ROOT_DIR/backend/requirements.txt" ]] && cp "$ROOT_DIR/backend/requirements.txt" "$RESOURCES_DIR/backend/"
cp -R "$ROOT_DIR/assets/branding/png" "$RESOURCES_DIR/branding/" 2>/dev/null || true
cp -R "$ROOT_DIR/assets/branding/svg" "$RESOURCES_DIR/branding/" 2>/dev/null || true
cp "$ROOT_DIR/LICENSE" "$RESOURCES_DIR/LICENSE" 2>/dev/null || true
cp "$ROOT_DIR/NOTICE" "$RESOURCES_DIR/NOTICE" 2>/dev/null || true

cat > "$CONTENTS/Info.plist" << 'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>Zalvik Voice</string>
    <key>CFBundleExecutable</key>
    <string>ZalvikVoice</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.zalvik.voice</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Zalvik Voice</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSArchitecturePriority</key>
    <array>
        <string>arm64</string>
    </array>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSMicrophoneUsageDescription</key>
    <string>Zalvik Voice records your voice locally on your Mac to build private voice profiles and offline dictation. Audio never leaves your device.</string>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
PLIST

echo "==> Ad-hoc signing bundle..."
codesign --force --deep --sign - "$APP_BUNDLE"
codesign --verify --verbose=2 "$APP_BUNDLE"

echo "==> Built: $APP_BUNDLE"
du -sh "$APP_BUNDLE"
