#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/Zalvik Voice.app"
DMG_PATH="$DIST_DIR/Zalvik-Voice-1.0.0-arm64.dmg"

if [[ ! -d "$APP_BUNDLE" ]]; then
  "$ROOT_DIR/scripts/build_app.sh"
fi

STAGING="$(mktemp -d)"
trap 'rm -rf "$STAGING"' EXIT
cp -R "$APP_BUNDLE" "$STAGING/Zalvik Voice.app"
ln -s /Applications "$STAGING/Applications"
mkdir -p "$STAGING/.background"
[[ -f "$ROOT_DIR/assets/branding/installer/dmg-background-680x440.png" ]] && cp "$ROOT_DIR/assets/branding/installer/dmg-background-680x440.png" "$STAGING/.background/background.png"
[[ -f "$ROOT_DIR/LICENSE" ]] && cp "$ROOT_DIR/LICENSE" "$STAGING/LICENSE.txt"
[[ -f "$ROOT_DIR/NOTICE" ]] && cp "$ROOT_DIR/NOTICE" "$STAGING/NOTICE.txt"

rm -f "$DMG_PATH"
hdiutil create -volname "Zalvik Voice" -srcfolder "$STAGING" -ov -format UDZO "$DMG_PATH"
shasum -a 256 "$DMG_PATH"
hdiutil verify "$DMG_PATH"
ls -lh "$DMG_PATH"
