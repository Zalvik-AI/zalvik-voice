#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 -m compileall -q backend packages/sdk/python
(cd web && npm ci --no-audit --no-fund && npm run build)
# Native installer/signing and model inference are separate release gates.
