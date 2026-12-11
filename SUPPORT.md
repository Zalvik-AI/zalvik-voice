# Getting Support

Before opening an issue, check the troubleshooting guides and diagnostics below.

## Quick Self-Checks

1. **Run Backend & Environment Audit**:
   ```bash
   python3 scripts/license_audit.py
   python3 -m unittest backend/tests/test_ecosystem_modules.py backend/tests/test_backend_phase2_phase4.py -v
   ```
2. **Check Installed Tools & Models**: Open **Infrastructure -> Diagnostics** in the Zalvik Voice app (or hit `GET /v1/diagnostics` on the local HTTP server) to inspect active Python binary paths, Hugging Face snapshots, FFmpeg path, and available RAM/disk.
3. **Verify Logs**: Recent backend worker events write to `~/Library/Application Support/ZalvikVoice/logs/backend.log`.

## Filing Reports

Use the structured issue templates inside `.github/ISSUE_TEMPLATE/` for:
- Bug Reports (`bug_report.yml`)
- Feature Requests (`feature_request.yml`)
- Model / Adapter Requests (`model_request.yml`)
- Performance Regressions (`performance_issue.yml`)
- Documentation Fixes (`docs_issue.yml`)

For private security vulnerabilities, follow [SECURITY.md](./SECURITY.md) instead of opening a public ticket.
