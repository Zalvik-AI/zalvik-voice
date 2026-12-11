"""Offline-first local model discovery and explicit user-triggered model downloads."""
from __future__ import annotations

import os
import platform
import shutil
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Callable, Optional


@dataclass
class DiscoveredModel:
    id: str
    repo_id: str
    name: str
    role: str  # "tts" | "asr" | "translation"
    engine: str
    snapshot_path: Optional[str]
    extra_path: Optional[str]
    size_mb: float
    expected_size_mb: float
    ready: bool
    commercial_ok: bool
    license: str
    notes: str

    def to_dict(self) -> dict:
        return asdict(self)


def get_hf_hub_dir() -> Path:
    if env_hub := os.environ.get("HF_HUB_CACHE"):
        return Path(env_hub).expanduser()
    if env_home := os.environ.get("HF_HOME"):
        return Path(env_home).expanduser() / "hub"
    return Path.home() / ".cache" / "huggingface" / "hub"


def _dir_size_mb(path: Path) -> float:
    total = 0
    seen_inodes: set[tuple[int, int]] = set()
    if not path.exists():
        return 0.0
    for item in path.rglob("*"):
        try:
            st = item.stat()
            if item.is_file():
                key = (st.st_dev, st.st_ino)
                if key not in seen_inodes:
                    seen_inodes.add(key)
                    total += st.st_size
        except OSError:
            continue
    return round(total / (1024 * 1024), 1)


def _preferred_snapshot(repo_dir: Path) -> Optional[Path]:
    snaps_dir = repo_dir / "snapshots"
    if not snaps_dir.exists():
        return None
    ref_main = repo_dir / "refs" / "main"
    if ref_main.exists():
        rev = ref_main.read_text().strip()
        cand = snaps_dir / rev
        if cand.exists():
            return cand
    snaps = sorted([p for p in snaps_dir.iterdir() if p.is_dir()])
    return snaps[-1] if snaps else None


def discover_omnivoice(hub_dir: Optional[Path] = None) -> DiscoveredModel:
    hub = hub_dir or get_hf_hub_dir()
    omni_dir = hub / "models--k2-fsa--OmniVoice"
    snaps = sorted([p for p in (omni_dir / "snapshots").glob("*") if p.is_dir()]) if omni_dir.exists() else []
    primary = _preferred_snapshot(omni_dir) if omni_dir.exists() else None
    if primary is None or not (primary / "model.safetensors").exists():
        valid_snaps = [s for s in snaps if (s / "model.safetensors").exists()]
        primary = valid_snaps[-1] if valid_snaps else primary

    tok_candidates: list[Path] = []
    if primary:
        tok_candidates.append(primary / "audio_tokenizer")
    tok_candidates.extend(s / "audio_tokenizer" for s in snaps)
    eustlb_dir = hub / "models--eustlb--higgs-audio-v2-tokenizer"
    if eustlb_dir.exists():
        pref_eustlb = _preferred_snapshot(eustlb_dir)
        if pref_eustlb:
            tok_candidates.append(pref_eustlb)
        tok_candidates.extend(sorted((eustlb_dir / "snapshots").glob("*")))

    tok_path: Optional[Path] = None
    for cand in tok_candidates:
        if (cand / "config.json").exists() and (cand / "model.safetensors").exists():
            tok_path = cand
            break

    size_mb = _dir_size_mb(omni_dir)
    if tok_path and eustlb_dir in tok_path.parents:
        size_mb = round(size_mb + _dir_size_mb(eustlb_dir), 1)

    ready = bool(
        primary
        and (primary / "model.safetensors").exists()
        and (primary / "config.json").exists()
        and (primary / "tokenizer.json").exists()
        and tok_path is not None
    )

    return DiscoveredModel(
        id="omnivoice-mlx",
        repo_id="k2-fsa/OmniVoice",
        name="OmniVoice 0.6B (Voice Cloning & 646 Languages)",
        role="tts",
        engine="mlx-bfloat16",
        snapshot_path=str(primary) if primary else None,
        extra_path=str(tok_path) if tok_path else None,
        size_mb=size_mb,
        expected_size_mb=3116.0,
        ready=ready,
        commercial_ok=False,
        license="Code: Apache-2.0 / MIT; Weights: CC-BY-NC; Tokenizer: Boson Higgs Audio 2 Community License",
        notes="Zero-shot voice cloning, voice design, non-verbal tags; Metal GPU MLX bfloat16.",
    )


def discover_kittentts(hub_dir: Optional[Path] = None) -> DiscoveredModel:
    hub = hub_dir or get_hf_hub_dir()
    kt_dir = hub / "models--KittenML--kitten-tts-mini-0.8"
    snap = _preferred_snapshot(kt_dir) if kt_dir.exists() else None
    ready = bool(
        snap
        and (snap / "kitten_tts_mini_v0_8.onnx").exists()
        and (snap / "voices.npz").exists()
        and (snap / "config.json").exists()
    )
    return DiscoveredModel(
        id="kitten-tts-mini",
        repo_id="KittenML/kitten-tts-mini-0.8",
        name="KittenTTS Mini 0.8 (Fast Commercial-Safe)",
        role="tts",
        engine="onnx",
        snapshot_path=str(snap) if snap else None,
        extra_path=None,
        size_mb=_dir_size_mb(kt_dir),
        expected_size_mb=78.0,
        ready=ready,
        commercial_ok=True,
        license="Apache-2.0",
        notes="78 MB lightweight ONNX engine with 8 preset voices (Bella, Jasper, Luna, Bruno, Rosie, Hugo, Kiki, Leo).",
    )


def discover_asr_models(hub_dir: Optional[Path] = None) -> list[DiscoveredModel]:
    hub = hub_dir or get_hf_hub_dir()
    found: list[DiscoveredModel] = []

    pk_dir = hub / "models--csukuangfj--sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8"
    pk_snap = _preferred_snapshot(pk_dir) if pk_dir.exists() else None
    pk_ready = bool(
        pk_snap
        and (pk_snap / "encoder.int8.onnx").exists()
        and (pk_snap / "decoder.int8.onnx").exists()
        and (pk_snap / "joiner.int8.onnx").exists()
        and (pk_snap / "tokens.txt").exists()
    )
    found.append(
        DiscoveredModel(
            id="sherpa-parakeet-v3",
            repo_id="csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8",
            name="Parakeet TDT 0.6B v3 (Fast & Punctuated)",
            role="asr",
            engine="sherpa-onnx",
            snapshot_path=str(pk_snap) if pk_snap else None,
            extra_path=None,
            size_mb=_dir_size_mb(pk_dir),
            expected_size_mb=640.0,
            ready=pk_ready,
            commercial_ok=True,
            license="CC-BY-4.0 / Apache-2.0",
            notes="~1s transcription with automatic punctuation & capitalization across 25 languages.",
        )
    )

    wt_dir = hub / "models--csukuangfj--sherpa-onnx-whisper-tiny"
    wt_snap = _preferred_snapshot(wt_dir) if wt_dir.exists() else None
    wt_ready = bool(
        wt_snap
        and (wt_snap / "tiny-encoder.int8.onnx").exists()
        and (wt_snap / "tiny-decoder.int8.onnx").exists()
        and (wt_snap / "tiny-tokens.txt").exists()
    )
    found.append(
        DiscoveredModel(
            id="sherpa-whisper-tiny",
            repo_id="csukuangfj/sherpa-onnx-whisper-tiny",
            name="Whisper Tiny (Ultra-Light)",
            role="asr",
            engine="sherpa-onnx",
            snapshot_path=str(wt_snap) if wt_snap else None,
            extra_path=None,
            size_mb=_dir_size_mb(wt_dir),
            expected_size_mb=245.0,
            ready=wt_ready,
            commercial_ok=True,
            license="MIT / Apache-2.0",
            notes="~0.3s transcription, minimal RAM footprint.",
        )
    )

    fw_dir = hub / "models--Systran--faster-whisper-large-v3"
    fw_snap = _preferred_snapshot(fw_dir) if fw_dir.exists() else None
    fw_ready = bool(fw_snap and (fw_snap / "model.bin").exists() and (fw_snap / "config.json").exists())
    found.append(
        DiscoveredModel(
            id="faster-whisper-large-v3",
            repo_id="Systran/faster-whisper-large-v3",
            name="Faster-Whisper Large-v3 (Max Accuracy, 99 Langs)",
            role="asr",
            engine="faster-whisper",
            snapshot_path=str(fw_snap) if fw_snap else None,
            extra_path=None,
            size_mb=_dir_size_mb(fw_dir),
            expected_size_mb=2948.0,
            ready=fw_ready,
            commercial_ok=True,
            license="MIT",
            notes="Highest accuracy with SRT/VTT word timestamps; isolated subprocess auto-reclaims ~3.2 GB RAM.",
        )
    )

    return found


def discover_translation_models(hub_dir: Optional[Path] = None) -> list[DiscoveredModel]:
    hub = hub_dir or get_hf_hub_dir()
    nllb_dir = hub / "models--facebook--nllb-200-distilled-600M"
    snap = _preferred_snapshot(nllb_dir) if nllb_dir.exists() else None
    ready = bool(
        snap
        and (snap / "config.json").exists()
        and ((snap / "pytorch_model.bin").exists() or (snap / "model.safetensors").exists())
    )
    return [
        DiscoveredModel(
            id="nllb-200-600m",
            repo_id="facebook/nllb-200-distilled-600M",
            name="NLLB-200 Distilled 600M (200-Lang Translation)",
            role="translation",
            engine="transformers",
            snapshot_path=str(snap) if snap else None,
            extra_path=None,
            size_mb=_dir_size_mb(nllb_dir),
            expected_size_mb=2300.0,
            ready=ready,
            commercial_ok=False,
            license="CC-BY-NC-4.0",
            notes="Fully offline 200-language text translation for dubbing & multilingual voice-overs.",
        )
    ]


def discover_ffmpeg() -> Optional[str]:
    candidates = [
        shutil.which("ffmpeg"),
        "/opt/homebrew/bin/ffmpeg",
        "/usr/local/bin/ffmpeg",
        "/usr/bin/ffmpeg",
    ]
    media_tools = Path.home() / "Library" / "Application Support" / "OmniVoice" / "media_tools"
    if media_tools.exists():
        for p in media_tools.rglob("ffmpeg"):
            candidates.append(str(p))
    for c in candidates:
        if c and os.path.isfile(c) and os.access(c, os.X_OK):
            return c
    return None


def download_model_from_hf(repo_id: str, progress_cb: Optional[Callable[[str], None]] = None) -> dict:
    """Explicit user-requested Hugging Face download for Setup Wizard / Model Manager."""
    os.environ.pop("HF_HUB_OFFLINE", None)
    os.environ.pop("TRANSFORMERS_OFFLINE", None)
    from huggingface_hub import snapshot_download

    if progress_cb:
        progress_cb(f"Downloading {repo_id} from Hugging Face...")
    path = snapshot_download(repo_id=repo_id, local_files_only=False)
    if repo_id == "k2-fsa/OmniVoice" and not (Path(path) / "audio_tokenizer" / "model.safetensors").exists():
        if progress_cb:
            progress_cb("Downloading HiggsAudioV2 acoustic tokenizer...")
        snapshot_download(repo_id="eustlb/higgs-audio-v2-tokenizer", local_files_only=False)
    os.environ["HF_HUB_OFFLINE"] = "1"
    os.environ["TRANSFORMERS_OFFLINE"] = "1"
    return {"repo_id": repo_id, "snapshot_path": path, "discovery": discover_all()}


def detect_compute_devices() -> dict:
    """Detect real CPU, RAM, and verified GPU accelerators cleanly without fabricating unsupported hardware."""
    import platform
    import subprocess
    import sys

    sys_name = platform.system()
    arch = platform.machine()
    cpu_count = os.cpu_count() or 1
    ram_gb = 0.0
    try:
        if sys_name == "Darwin":
            mem_bytes = int(subprocess.check_output(["sysctl", "-n", "hw.memsize"], text=True).strip())
            ram_gb = round(mem_bytes / (1024 ** 3), 1)
        elif hasattr(os, "sysconf") and "SC_PHYS_PAGES" in os.sysconf_names:
            ram_gb = round((os.sysconf("SC_PHYS_PAGES") * os.sysconf("SC_PAGE_SIZE")) / (1024 ** 3), 1)
    except Exception:
        pass

    mlx_ok = False
    try:
        import mlx.core as mx
        mlx_ok = bool(mx.metal.is_available())
    except Exception:
        pass

    torch_mps = False
    torch_cuda = False
    cuda_name = None
    cuda_vram_mb = 0.0
    rocm_ok = False
    try:
        import torch
        torch_mps = bool(hasattr(torch.backends, "mps") and torch.backends.mps.is_available())
        torch_cuda = bool(torch.cuda.is_available())
        if torch_cuda:
            cuda_name = torch.cuda.get_device_name(0)
            cuda_vram_mb = round(torch.cuda.get_device_properties(0).total_memory / (1024 * 1024), 1)
        rocm_ok = bool(getattr(torch.version, "hip", None))
    except Exception:
        pass

    active = "CPU"
    if mlx_ok:
        active = f"Apple Silicon MLX Metal ({arch})"
    elif torch_cuda:
        active = f"ROCm ({cuda_name})" if rocm_ok else f"NVIDIA CUDA ({cuda_name})"
    elif torch_mps:
        active = f"Apple MPS ({arch})"

    return {
        "os": sys_name,
        "arch": arch,
        "python_version": platform.python_version(),
        "python_executable": sys.executable,
        "cpu_cores": cpu_count,
        "system_ram_gb": ram_gb,
        "mlx_available": mlx_ok,
        "mps_available": torch_mps,
        "cuda_available": torch_cuda,
        "rocm_available": rocm_ok,
        "gpu_mem_mb": cuda_vram_mb,
        "active_device": active,
    }


def delete_model_cache(repo_id: str, hub_dir: Optional[Path] = None) -> dict:
    """Safely delete a downloaded Hugging Face repo cache folder to reclaim SSD space."""
    hub = hub_dir or get_hf_hub_dir()
    folder_name = "models--" + repo_id.strip().replace("/", "--")
    target = (hub / folder_name).resolve()
    if hub.resolve() not in target.parents:
        raise ValueError("Refusing to delete path outside Hugging Face cache.")
    reclaimed_mb = _dir_size_mb(target) if target.exists() else 0.0
    if target.exists():
        shutil.rmtree(target)
    return {"repo_id": repo_id, "reclaimed_mb": reclaimed_mb, "discovery": discover_all()}


def run_diagnostics() -> dict:
    """Collect real dependency, FFmpeg, model, and writable path checks."""
    import importlib
    import subprocess

    mods = {}
    for name in ("mlx", "omnivoice", "kittentts", "sherpa_onnx", "faster_whisper", "transformers", "scipy", "torch", "fastapi"):
        try:
            m = importlib.import_module(name)
            mods[name] = getattr(m, "__version__", "installed")
        except Exception:
            mods[name] = "missing"

    ffmpeg = discover_ffmpeg()
    ffmpeg_ver = None
    if ffmpeg:
        try:
            ffmpeg_ver = subprocess.check_output([ffmpeg, "-version"], text=True).splitlines()[0]
        except Exception:
            ffmpeg_ver = "found"

    hub = get_hf_hub_dir()
    env_dir = os.environ.get("ZALVIK_DATA_DIR", "").strip()
    if env_dir:
        app_sup = Path(env_dir).expanduser()
    elif platform.system() == "Darwin":
        app_sup = Path.home() / "Library" / "Application Support" / "ZalvikVoice"
    elif os.name == "nt":
        app_sup = Path(os.environ.get("LOCALAPPDATA") or (Path.home() / "AppData" / "Local")) / "ZalvikVoice"
    else:
        app_sup = Path(os.environ.get("XDG_DATA_HOME") or (Path.home() / ".local" / "share")) / "zalvik-voice"
    app_sup.mkdir(parents=True, exist_ok=True)
    return {
        "hardware": detect_compute_devices(),
        "packages": mods,
        "ffmpeg_path": ffmpeg,
        "ffmpeg_version": ffmpeg_ver,
        "hf_hub_dir": str(hub),
        "hf_hub_exists": hub.exists(),
        "app_support_writable": os.access(app_sup, os.W_OK),
        "free_disk_gb": round(shutil.disk_usage(Path.home()).free / (1024 ** 3), 1),
    }


def discover_all() -> dict:
    tts_models = [discover_omnivoice(), discover_kittentts()]
    asr_models = discover_asr_models()
    translation_models = discover_translation_models()
    return {
        "hf_hub_dir": str(get_hf_hub_dir()),
        "tts": next((m.to_dict() for m in tts_models if m.ready), tts_models[0].to_dict()),
        "tts_models": [m.to_dict() for m in tts_models],
        "asr_models": [m.to_dict() for m in asr_models],
        "translation_models": [m.to_dict() for m in translation_models],
        "ffmpeg_path": discover_ffmpeg(),
    }
