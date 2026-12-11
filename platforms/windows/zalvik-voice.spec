# PyInstaller specification for Zalvik Voice (Windows x64)
# Note: Build on Windows via: pyinstaller platforms/windows/zalvik-voice.spec
# -*- mode: python ; coding: utf-8 -*-
from pathlib import Path

ROOT = Path(SPECPATH).resolve().parents[1]

a = Analysis(
    [str(ROOT / "scripts" / "desktop_companion.py")],
    pathex=[str(ROOT), str(ROOT / "backend")],
    binaries=[],
    datas=[
        (str(ROOT / "backend"), "backend"),
        (str(ROOT / "assets" / "branding"), "assets/branding"),
        (str(ROOT / "LICENSE"), "."),
        (str(ROOT / "NOTICE"), "."),
    ],
    hiddenimports=["uvicorn", "fastapi", "soundfile", "scipy", "PIL", "pystray"],
    hookspath=[],
    runtime_hooks=[],
    excludes=["mlx", "mlx_audio"],
    noarchive=False,
)
pyz = PYZ(a.pure)
exe = EXE(
    pyz,
    a.scripts,
    [],
    exclude_binaries=True,
    name="ZalvikVoice",
    debug=False,
    strip=False,
    upx=True,
    console=False,
    icon=str(ROOT / "assets" / "branding" / "windows" / "zalvik-voice.ico"),
)
coll = COLLECT(
    exe,
    a.binaries,
    a.datas,
    strip=False,
    upx=True,
    name="ZalvikVoice",
)
