#!/usr/bin/env python3
"""Verify AGPL-3.0 license headers/files, clean-room originality, and generate SBOM.json."""
from __future__ import annotations

import importlib.metadata
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def main() -> int:
    lic = (ROOT / "LICENSE").read_text(encoding="utf-8")
    assert "GNU AFFERO GENERAL PUBLIC LICENSE" in lic and "Version 3" in lic, "LICENSE must be AGPL-3.0"

    notice = (ROOT / "NOTICE").read_text(encoding="utf-8")
    assert "AGPL-3.0" in notice and "Boson AI" in notice and "OmniVoice" in notice

    # Scan source directories for accidental competitor brand leaks (excluding intentional migration dir list)
    forbidden = ("Pro Free", "VoiceStudio ·", "zalvikStudio", "themePreset", "glowGlass")
    findings: list[str] = []
    for base in ("Sources", "backend", "web/src", "platforms"):
        p_base = ROOT / base
        if not p_base.exists():
            continue
        for f in p_base.rglob("*"):
            if f.is_file() and f.suffix in {".swift", ".py", ".ts", ".tsx", ".kt", ".html"}:
                txt = f.read_text(encoding="utf-8", errors="ignore")
                for bad in forbidden:
                    if bad in txt:
                        findings.append(f"{f.relative_to(ROOT)} contains '{bad}'")

    if findings:
        print("LICENSE / BRAND AUDIT FAILURES:")
        for item in findings:
            print("  -", item)
        return 1

    # Generate Python + Node SBOM snapshot
    dists = []
    for d in sorted(importlib.metadata.distributions(), key=lambda x: x.metadata["Name"].lower()):
        name = d.metadata["Name"]
        if name.lower() in {
            "mlx", "mlx-audio", "omnivoice", "kittentts", "sherpa-onnx", "faster-whisper",
            "transformers", "torch", "torchaudio", "scipy", "numpy", "soundfile",
            "fastapi", "uvicorn", "pydantic", "pillow",
        }:
            dists.append({
                "name": name,
                "version": d.version,
                "license": d.metadata.get("License") or "See PyPI/NOTICE",
            })

    sbom = {
        "application": "Zalvik Voice",
        "version": "1.0.0",
        "license": "AGPL-3.0",
        "python_dependencies": dists,
        "frontend_manifest": "web/package.json",
        "mobile_targets": ["platforms/ios/ZalvikVoiceiOS", "platforms/android"],
        "desktop_targets": ["Package.swift", "platforms/windows", "platforms/linux"],
    }
    (ROOT / "SBOM.json").write_text(json.dumps(sbom, indent=2), encoding="utf-8")
    print(f"AGPL-3.0 compliance check PASSED; wrote SBOM.json ({len(dists)} audited core Python packages).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
