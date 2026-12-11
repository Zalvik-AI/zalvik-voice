## Summary

- What changed and why?

## Verification Checklist

- [ ] `python3 scripts/license_audit.py` passes cleanly (GNU AGPL-3.0 + `NOTICE` preserved, `SBOM.json` clean)
- [ ] `python3 -m unittest backend/tests/test_ecosystem_modules.py backend/tests/test_backend_phase2_phase4.py -v` passes
- [ ] `./web/node_modules/.bin/tsc -p packages/sdk/js/tsconfig.json --noEmit` passes (if SDK changed)
- [ ] `bash ./scripts/build_app.sh` & `codesign --verify --deep --strict "dist/Zalvik Voice.app"` passes (if macOS app changed)
- [ ] `cd web && npm run build` passes (if `web/` changed)
- [ ] No API keys, credentials, personal voice recordings, or large model weights included in diff
