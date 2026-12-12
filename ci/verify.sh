#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 -m compileall -q backend packages/sdk/python
CI_VENV=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/voice-ci.XXXXXX")
trap 'rm -rf "$CI_VENV"' EXIT
python3 -m venv "$CI_VENV"
"$CI_VENV/bin/python" -m pip install --disable-pip-version-check -r ci/python-tests.txt
"$CI_VENV/bin/python" -m unittest \
  backend.tests.test_backend_phase2_phase4.BackendPhase2Tests.test_03_dsp_editing_denoise_stems_timeline \
  backend.tests.test_backend_phase2_phase4.BackendPhase2Tests.test_04_profile_bundles_and_workspace_backup_safe_zip
(cd web && npm ci --no-audit --no-fund && npm run build)
# Native installer/signing and model inference are separate release gates.
