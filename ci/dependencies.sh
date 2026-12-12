#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
(cd web && npm audit --package-lock-only --omit=dev --audit-level=high)
