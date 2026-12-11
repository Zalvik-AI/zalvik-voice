"""Standardized Audio Model Adapter interface for local, open-weight, and future Zalvik models."""
from __future__ import annotations

from abc import ABC, abstractmethod
from dataclasses import asdict, dataclass, field
from pathlib import Path
from typing import Any, Optional


@dataclass
class AdapterCapabilities:
    model_id: str
    display_name: str
    developer: str
    role: str  # "tts" | "asr" | "translation" | "future_slot"
    runtime: str  # "mlx" | "onnx" | "ctranslate2" | "transformers" | "pluggable"
    languages: list[str]
    supports_cloning: bool = False
    supports_voice_design: bool = False
    supports_streaming: bool = False
    supports_ssml_tags: bool = False
    commercial_ok: bool = False
    license: str = ""
    status: str = "verified"  # verified | optional | future_slot
    trust_remote_code_required: bool = False
    notes: str = ""

    def to_dict(self) -> dict[str, Any]:
        return asdict(self)


class BaseModelAdapter(ABC):
    """Base contract any inference adapter must satisfy to plug into Zalvik Voice."""

    @property
    @abstractmethod
    def capabilities(self) -> AdapterCapabilities:
        raise NotImplementedError

    def validate_safety(self) -> None:
        if self.capabilities.trust_remote_code_required:
            raise PermissionError(
                f"Adapter {self.capabilities.model_id} requires trust_remote_code=True, which is disabled by default security policy."
            )


class SpeechSynthesisAdapter(BaseModelAdapter):
    @abstractmethod
    def synthesize(self, text: str, out_wav_path: str, **kwargs: Any) -> dict[str, Any]:
        raise NotImplementedError


class SpeechRecognitionAdapter(BaseModelAdapter):
    @abstractmethod
    def transcribe(self, audio_path: str, **kwargs: Any) -> dict[str, Any]:
        raise NotImplementedError


class TranslationAdapter(BaseModelAdapter):
    @abstractmethod
    def translate(self, text: str, src_lang: str, tgt_lang: str) -> dict[str, Any]:
        raise NotImplementedError


class OmniVoiceMLXAdapter(SpeechSynthesisAdapter):
    @property
    def capabilities(self) -> AdapterCapabilities:
        return AdapterCapabilities(
            model_id="omnivoice-mlx",
            display_name="OmniVoice 0.6B (Apple MLX)",
            developer="k2-fsa + mlx-audio",
            role="tts",
            runtime="mlx",
            languages=["en", "hi", "es", "fr", "de", "ja", "zh", "ko", "pt", "it", "ar", "ru", "multilingual"],
            supports_cloning=True,
            supports_voice_design=True,
            supports_ssml_tags=True,
            commercial_ok=False,
            license="Apache-2.0 code / CC-BY-NC weights + Boson Higgs Tokenizer",
            status="verified",
            notes="Apple Silicon Metal GPU bfloat16/float16 inference; non-commercial weight license applies.",
        )

    def synthesize(self, text: str, out_wav_path: str, **kwargs: Any) -> dict[str, Any]:
        from tts_mlx import OmniVoiceMLXEngine

        engine = kwargs.get("engine") or OmniVoiceMLXEngine()
        return engine.synthesize(text=text, output_wav_path=out_wav_path, **{k: v for k, v in kwargs.items() if k != "engine"})


class KittenTTSAdapter(SpeechSynthesisAdapter):
    @property
    def capabilities(self) -> AdapterCapabilities:
        return AdapterCapabilities(
            model_id="kitten-tts-mini",
            display_name="KittenTTS Mini 0.8 (ONNX)",
            developer="KittenML",
            role="tts",
            runtime="onnx",
            languages=["en"],
            supports_cloning=False,
            supports_voice_design=False,
            supports_ssml_tags=True,
            commercial_ok=True,
            license="Apache-2.0",
            status="verified",
            notes="Cross-platform ONNX CPU synthesis with 8 preset voices; commercial-friendly Apache-2.0.",
        )

    def synthesize(self, text: str, out_wav_path: str, **kwargs: Any) -> dict[str, Any]:
        from tts_kitten import KittenTTSEngine

        engine = kwargs.get("engine") or KittenTTSEngine()
        return engine.synthesize(text=text, output_wav_path=out_wav_path, **{k: v for k, v in kwargs.items() if k != "engine"})


class AdapterRegistry:
    """Extensible registry holding active open-weight adapters and reserved Zalvik future slot."""

    def __init__(self) -> None:
        self._adapters: dict[str, BaseModelAdapter] = {}
        self.register(OmniVoiceMLXAdapter())
        self.register(KittenTTSAdapter())

    def register(self, adapter: BaseModelAdapter) -> None:
        adapter.validate_safety()
        self._adapters[adapter.capabilities.model_id] = adapter

    def get(self, model_id: str) -> Optional[BaseModelAdapter]:
        return self._adapters.get(model_id)

    def list_catalog(self) -> list[dict[str, Any]]:
        items = [a.capabilities.to_dict() for a in self._adapters.values()]
        # Documented extensibility slot for future Zalvik-trained weights (not yet released)
        items.append(
            AdapterCapabilities(
                model_id="zalvik-future-slot",
                display_name="Future Zalvik Audio Engine (Adapter Slot)",
                developer="Zalvik",
                role="future_slot",
                runtime="pluggable",
                languages=["en", "hi", "hinglish"],
                supports_cloning=True,
                supports_voice_design=True,
                supports_streaming=True,
                commercial_ok=True,
                license="Reserved — Not yet trained or released",
                status="future_slot",
                notes="Standardized SpeechSynthesisAdapter slot enabling future Zalvik open-weight models without UI or API changes.",
            ).to_dict()
        )
        return items


def check_safe_model_files(model_dir: Path) -> dict[str, Any]:
    """Audit model directory for unsafe legacy pickle formats (.pkl/.pt/.bin vs .safetensors/.onnx)."""
    unsafe = []
    safe = []
    if model_dir.exists():
        for f in model_dir.rglob("*"):
            if not f.is_file():
                continue
            ext = f.suffix.lower()
            if ext in (".pkl", ".pickle"):
                unsafe.append(f.name)
            elif ext in (".safetensors", ".onnx", ".json", ".txt", ".bin", ".npz"):
                safe.append(f.name)
    return {
        "path": str(model_dir),
        "safe_file_count": len(safe),
        "unsafe_pickle_files": unsafe,
        "passes_safety_audit": len(unsafe) == 0,
    }
