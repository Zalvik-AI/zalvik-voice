"""Portable voice profile bundle export/import (.zalvikvoice) and workspace backup/restore."""
from __future__ import annotations

import json
import shutil
import uuid
import zipfile
from pathlib import Path
from typing import Any, Optional


def _safe_extract_member(zf: zipfile.ZipFile, member: zipfile.ZipInfo, dest_root: Path) -> Optional[Path]:
    rel = Path(member.filename)
    if rel.is_absolute() or ".." in rel.parts:
        return None
    target = (dest_root / rel).resolve()
    if dest_root.resolve() not in target.parents and target != dest_root.resolve():
        return None
    if member.is_dir():
        target.mkdir(parents=True, exist_ok=True)
        return target
    target.parent.mkdir(parents=True, exist_ok=True)
    with zf.open(member, "r") as src, open(target, "wb") as dst:
        shutil.copyfileobj(src, dst)
    return target


def export_voice_profile_bundle(profile: dict[str, Any], out_zip_path: str) -> dict[str, Any]:
    out = Path(out_zip_path)
    out.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        zf.writestr("profile.json", json.dumps(profile, indent=2))
        for key in ("promptNpzPath", "previewWavPath", "sourceAudioPath"):
            p_str = profile.get(key)
            if p_str and Path(p_str).is_file():
                zf.write(p_str, arcname=f"assets/{Path(p_str).name}")
    return {"out_path": str(out), "bytes": out.stat().st_size}


def import_voice_profile_bundle(zip_path: str, profiles_dir: Path) -> dict[str, Any]:
    src_zip = Path(zip_path)
    if not src_zip.is_file():
        raise FileNotFoundError(f"Profile archive not found: {zip_path}")
    new_id = str(uuid.uuid4())[:8].lower()
    target_dir = profiles_dir / new_id
    target_dir.mkdir(parents=True, exist_ok=True)

    with zipfile.ZipFile(src_zip, "r") as zf:
        for member in zf.infolist():
            _safe_extract_member(zf, member, target_dir)

    meta_file = target_dir / "profile.json"
    if not meta_file.exists():
        raise ValueError("Invalid .zalvikvoice archive: missing profile.json")
    prof = json.loads(meta_file.read_text(encoding="utf-8"))
    prof["id"] = new_id
    for key, fallback in (
        ("promptNpzPath", "prompt.npz"),
        ("previewWavPath", "preview.wav"),
        ("sourceAudioPath", "source.wav"),
    ):
        orig = Path(str(prof.get(key) or fallback)).name
        cand = target_dir / "assets" / orig
        if cand.exists():
            prof[key] = str(cand)
        else:
            cand2 = target_dir / fallback
            if cand2.exists():
                prof[key] = str(cand2)
    return prof


def export_workspace_backup(app_support_dir: Path, out_zip_path: str) -> dict[str, Any]:
    out = Path(out_zip_path)
    out.parent.mkdir(parents=True, exist_ok=True)
    count = 0
    with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_DEFLATED) as zf:
        for json_name in ("settings.json", "profiles.json", "projects.json", "glossary.json", "history.json", "workers.json"):
            fp = app_support_dir / json_name
            if fp.is_file():
                zf.write(fp, arcname=json_name)
                count += 1
        prof_dir = app_support_dir / "profiles"
        if prof_dir.exists():
            for item in prof_dir.rglob("*"):
                if item.is_file():
                    zf.write(item, arcname=str(item.relative_to(app_support_dir)))
                    count += 1
    return {"out_path": str(out), "files": count, "bytes": out.stat().st_size}


def restore_workspace_backup(zip_path: str, app_support_dir: Path) -> dict[str, Any]:
    src = Path(zip_path)
    if not src.is_file():
        raise FileNotFoundError(f"Backup archive not found: {zip_path}")
    restored = 0
    with zipfile.ZipFile(src, "r") as zf:
        for member in zf.infolist():
            res = _safe_extract_member(zf, member, app_support_dir)
            if res is not None and not member.is_dir():
                restored += 1
    return {"restored_files": restored}
