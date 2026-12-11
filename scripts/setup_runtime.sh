#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_SUPPORT="$HOME/Library/Application Support/ZalvikVoice"
VENV_DIR="$APP_SUPPORT/runtime/.venv"

echo "==> Provisioning Zalvik managed Python runtime at: $VENV_DIR"
mkdir -p "$APP_SUPPORT/runtime"

if command -v uv >/dev/null 2>&1; then
  uv venv --python 3.11 "$VENV_DIR"
  uv pip install --python "$VENV_DIR/bin/python" -r "$ROOT_DIR/backend/requirements.txt"
elif command -v python3 >/dev/null 2>&1; then
  python3 -m venv "$VENV_DIR"
  "$VENV_DIR/bin/pip" install --upgrade pip
  "$VENV_DIR/bin/pip" install -r "$ROOT_DIR/backend/requirements.txt"
else
  echo "ERROR: Neither 'uv' nor 'python3' was found in PATH." >&2
  exit 1
fi

echo "==> Runtime ready: $VENV_DIR/bin/python"
