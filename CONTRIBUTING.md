# Contributing to Zalvik Voice

Thank you for helping improve **Zalvik Voice**!

## Licensing & Attribution Policy

1. **Software License (`GNU AGPL-3.0`)**: Original Zalvik Voice application code, SwiftUI views, mobile clients, Python workers, SDKs, CLI, and documentation are contributed under the **GNU Affero General Public License v3.0 (AGPL-3.0)** ([LICENSE](./LICENSE)).
2. **Third-Party Weights & Attribution**: Upstream machine learning weights retain their original licenses (Apache-2.0, MIT, CC-BY-4.0, CC-BY-NC, Boson Higgs Audio 2 Community License). Preserve attributions in [NOTICE](./NOTICE) and [THIRD_PARTY_NOTICES.md](./THIRD_PARTY_NOTICES.md). Never pass off restricted weights as Apache-2.0.
3. **Original Identity**: Never copy competitor branding, assets, or deceptive copy into Zalvik Voice. Run `python3 scripts/license_audit.py` before opening a PR.
4. **Offline-First & No Fake Code**: Every UI control must trigger genuine backend or system logic. Do not introduce fabricated metrics, placeholder inference, mandatory login gates, or telemetry beacons.
5. **No Binary Weights or Secrets in Git**: Never commit `.safetensors`, `.onnx`, `.bin`, `.dmg`, `.app`, `.ipa`, `.apk`, `.env`, API keys, or personal recordings.

---

## Local Verification Commands

```bash
# 1. License & clean-room audit
python3 scripts/license_audit.py

# 2. Backend, SDK, workflow & REST API tests
python3 -m unittest backend/tests/test_ecosystem_modules.py backend/tests/test_backend_phase2_phase4.py -v

# 3. TypeScript SDK typecheck
./web/node_modules/.bin/tsc -p packages/sdk/js/tsconfig.json --noEmit

# 4. macOS release build & bundle signature verify
bash ./scripts/build_app.sh
codesign --verify --deep --strict "dist/Zalvik Voice.app"

# 5. Website build check
cd web && npm install && npm run build
```

## Pull Request Checklist

- [ ] `scripts/license_audit.py` passes cleanly and preserves AGPL-3.0 / `NOTICE` headers.
- [ ] New Python features adhere to typed JSON frames in `backend/worker.py` and keep `-B` / `PYTHONDONTWRITEBYTECODE=1` safety inside app bundles.
- [ ] All backend unit & e2e tests (`backend/tests/`) pass without skipped checks.
- [ ] Documentation under `docs/` and `web/` accurately reflects verified vs unverified targets.
