# Releasing Zalvik Voice

Zalvik Voice publishes verified macOS installers (`Zalvik-Voice-<VERSION>-arm64.dmg`), transparent SHA-256 manifests (`web/public/releases.json`), and local release bundles without requiring user logins.

---

## Release Checklist (Always Require Explicit Maintainer Approval Before Public Publishing)

1. **Pre-Release Verification & Secret Audit**
   - Verify clean working tree and ensure zero secrets, credentials, `.env`, or local model caches are tracked (`git status`, grep scan across history).
   - Run `python3 scripts/license_audit.py` to refresh `SBOM.json`.
   - Run the complete backend, SDK, and TypeScript checks:
     ```bash
     python3 -m unittest backend/tests/test_ecosystem_modules.py backend/tests/test_backend_phase2_phase4.py -v
     ./web/node_modules/.bin/tsc -p packages/sdk/js/tsconfig.json --noEmit
     ```

2. **Bump Version & Rebuild macOS Bundle + DMG**
   - Confirm `CFBundleShortVersionString` in `scripts/build_app.sh` and app constants in `Sources/ZalvikVoice/Models/AppModels.swift` and `Sources/ZalvikVoice/Services/UpdateService.swift`.
   - Build and sign:
     ```bash
     bash ./scripts/build_app.sh
     bash ./scripts/package_dmg.sh
     ./dist/"Zalvik Voice.app"/Contents/MacOS/ZalvikVoice --snapshot-dir /tmp/zv-verify
     codesign --verify --deep --strict "dist/Zalvik Voice.app"
     shasum -a 256 dist/Zalvik-Voice-<VERSION>-arm64.dmg
     ```

3. **Assemble Local Release Staging Directory (`release/v<VERSION>/`)**
   - Copy verified DMG, `SHA256SUMS.txt`, `SBOM.json`, `LICENSE`, `NOTICE`, `THIRD_PARTY_NOTICES.md`, `benchmarks/BENCHMARK_REPORT.md`, and release notes into `release/v<VERSION>/`.

4. **Update `web/public/releases.json` & Deploy Site**
   - Update `version`, `build`, `published_at`, `sha256`, `dmg_url`, `size_bytes`, and `notes`.
   - Verify `cd web && npm run build`, then update live static/PWA deployment if authorized.

5. **Public GitHub Tag / Release (Only After Owner Approval)**
   - Once the project owner explicitly approves public release, tag the release and attach `SHA256SUMS.txt` alongside built artifacts from macOS and platform CI runners.
