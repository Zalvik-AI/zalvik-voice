#!/usr/bin/env bash
# Package Zalvik Voice .deb (amd64/arm64) on Ubuntu/Debian hosts.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
VERSION="1.0.0"
ARCH="${1:-amd64}"
PKG_ROOT="$(mktemp -d)/zalvik-voice_${VERSION}_${ARCH}"
trap 'rm -rf "$(dirname "$PKG_ROOT")"' EXIT

mkdir -p "$PKG_ROOT/DEBIAN" \
  "$PKG_ROOT/opt/zalvik-voice/backend" \
  "$PKG_ROOT/opt/zalvik-voice/scripts" \
  "$PKG_ROOT/usr/bin" \
  "$PKG_ROOT/usr/share/applications" \
  "$PKG_ROOT/usr/share/licenses/zalvik-voice"

cp "$ROOT_DIR"/backend/*.py "$PKG_ROOT/opt/zalvik-voice/backend/"
cp "$ROOT_DIR/backend/requirements.txt" "$PKG_ROOT/opt/zalvik-voice/backend/"
cp "$ROOT_DIR/scripts/desktop_companion.py" "$PKG_ROOT/opt/zalvik-voice/scripts/"
cp -R "$ROOT_DIR/assets/branding" "$PKG_ROOT/opt/zalvik-voice/branding"
cp "$ROOT_DIR/LICENSE" "$PKG_ROOT/usr/share/licenses/zalvik-voice/LICENSE"
cp "$ROOT_DIR/NOTICE" "$PKG_ROOT/usr/share/licenses/zalvik-voice/NOTICE"
cp "$ROOT_DIR/platforms/linux/zalvik-voice.desktop" "$PKG_ROOT/usr/share/applications/"

for sz in 16 32 48 64 128 256 512; do
  mkdir -p "$PKG_ROOT/usr/share/icons/hicolor/${sz}x${sz}/apps"
  cp "$ROOT_DIR/assets/branding/linux/hicolor/${sz}x${sz}/apps/zalvik-voice.png" \
     "$PKG_ROOT/usr/share/icons/hicolor/${sz}x${sz}/apps/zalvik-voice.png"
done
mkdir -p "$PKG_ROOT/usr/share/icons/hicolor/scalable/apps"
cp "$ROOT_DIR/assets/branding/linux/hicolor/scalable/apps/zalvik-voice.svg" \
   "$PKG_ROOT/usr/share/icons/hicolor/scalable/apps/zalvik-voice.svg"

cat > "$PKG_ROOT/usr/bin/zalvik-voice" << 'EOF'
#!/usr/bin/env bash
exec python3 /opt/zalvik-voice/scripts/desktop_companion.py "$@"
EOF
chmod +x "$PKG_ROOT/usr/bin/zalvik-voice"

cat > "$PKG_ROOT/DEBIAN/control" << EOF
Package: zalvik-voice
Version: ${VERSION}
Section: sound
Priority: optional
Architecture: ${ARCH}
Maintainer: Zalvik <opensource@zalvik.ai>
Depends: python3 (>= 3.11), ffmpeg, python3-venv
License: AGPL-3.0
Description: Zalvik Voice Local-First AI Audio Workstation
 Private local TTS, voice cloning, ASR transcription, stem separation, and video dubbing.
EOF

mkdir -p "$ROOT_DIR/dist"
dpkg-deb --build "$PKG_ROOT" "$ROOT_DIR/dist/zalvik-voice_${VERSION}_${ARCH}.deb"
ls -lh "$ROOT_DIR/dist/zalvik-voice_${VERSION}_${ARCH}.deb"
