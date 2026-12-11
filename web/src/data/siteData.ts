import m5Benchmarks from "./m5_16gb_results.json";
import demosCatalog from "../../public/demos/demos.json";
import releaseManifest from "../../public/releases.json";

export const SITE_URL = "https://zalvik-voice.vercel.app";
export const REPO_URL = "https://github.com/Zalvik-AI/zalvik-voice";

export const M5_BENCHMARKS = m5Benchmarks;
export const DEMO_CLIPS = demosCatalog;
export const RELEASE_INFO = releaseManifest;
export const PUBLIC_DOWNLOAD_ENABLED = process.env.NEXT_PUBLIC_VOICE_DOWNLOAD_ENABLED === "1";

export interface ModelCatalogEntry {
  id: string;
  name: string;
  developer: string;
  role: "TTS Synthesis" | "Speech Recognition (ASR)" | "Translation" | "Future Slot";
  runtime: string;
  footprintMb: number;
  languages: string;
  capabilities: string[];
  commercialOk: boolean;
  license: string;
  status: "Verified Offline" | "Reserved Adapter Slot";
  notes: string;
}

export const MODEL_CATALOG: ModelCatalogEntry[] = [
  {
    id: "omnivoice-mlx",
    name: "OmniVoice 0.6B (MLX bfloat16)",
    developer: "k2-fsa + mlx-audio",
    role: "TTS Synthesis",
    runtime: "Apple MLX Metal / PyTorch",
    footprintMb: 3116,
    languages: "646 languages + Hinglish & SSML cues",
    capabilities: ["Zero-Shot Voice Cloning", "Text-Driven Voice Design", "Multi-Speaker Dialogue", "Inline Audio Cues"],
    commercialOk: false,
    license: "Code: Apache-2.0 / MIT; Weights: CC-BY-NC + Boson Higgs Tokenizer",
    status: "Verified Offline",
    notes: "Primary Apple Silicon Metal GPU voice cloning and expressive synthesis engine. Upstream weights restrict commercial redistribution.",
  },
  {
    id: "kitten-tts-mini",
    name: "KittenTTS Mini 0.8 (8 Preset Voices)",
    developer: "KittenML",
    role: "TTS Synthesis",
    runtime: "ONNX Runtime (CPU)",
    footprintMb: 78,
    languages: "English",
    capabilities: ["Fast CPU Inference", "8 Curated Studio Voices", "SSML Prosody & Breaks"],
    commercialOk: true,
    license: "Apache-2.0",
    status: "Verified Offline",
    notes: "78 MB cross-platform commercial-friendly ONNX model; runs comfortably on modest laptops and CPU workers.",
  },
  {
    id: "sherpa-parakeet-v3",
    name: "Parakeet TDT 0.6B v3 INT8",
    developer: "NVIDIA NeMo / k2-fsa Sherpa-ONNX",
    role: "Speech Recognition (ASR)",
    runtime: "Sherpa-ONNX INT8",
    footprintMb: 640,
    languages: "25 European & technical languages",
    capabilities: ["Punctuated Transcription", "SRT / VTT Subtitles", "Voice Clone Auto-Transcript"],
    commercialOk: true,
    license: "CC-BY-4.0 / Apache-2.0",
    status: "Verified Offline",
    notes: "High-speed quantized ONNX recognizer used for dictation, reference audio auto-trim, and video subtitle pipelines.",
  },
  {
    id: "sherpa-whisper-tiny",
    name: "Whisper Tiny (ONNX Ultra-Light)",
    developer: "OpenAI / Sherpa-ONNX",
    role: "Speech Recognition (ASR)",
    runtime: "Sherpa-ONNX INT8",
    footprintMb: 245,
    languages: "Multilingual (low-RAM mode)",
    capabilities: ["Sub-second Dictation", "Low-Memory Fallback"],
    commercialOk: true,
    license: "MIT / Apache-2.0",
    status: "Verified Offline",
    notes: "Ideal for low-memory dictation and quick draft transcription on thin hardware.",
  },
  {
    id: "faster-whisper-large-v3",
    name: "Faster-Whisper Large-v3",
    developer: "OpenAI / Systran CTranslate2",
    role: "Speech Recognition (ASR)",
    runtime: "CTranslate2 (INT8 / float16)",
    footprintMb: 3090,
    languages: "99 languages (incl. Hindi, Hinglish, Urdu, Arabic, Japanese)",
    capabilities: ["Maximum Accuracy ASR", "Timestamps for SRT/VTT", "Full-Episode Transcription"],
    commercialOk: true,
    license: "MIT",
    status: "Verified Offline",
    notes: "Maximum multilingual accuracy for studio dubbing, interviews, and Indian/Asian language transcription.",
  },
  {
    id: "nllb-200-distilled-600m",
    name: "NLLB-200 Distilled 600M",
    developer: "Meta AI",
    role: "Translation",
    runtime: "Transformers / Safetensors (Offline)",
    footprintMb: 2400,
    languages: "200 written languages",
    capabilities: ["Offline Video Dub Translation", "Subprocess Memory Isolation"],
    commercialOk: false,
    license: "CC-BY-NC-4.0",
    status: "Verified Offline",
    notes: "Executes in an isolated offline subprocess to keep unified RAM spikes bounded during end-to-end dubbing.",
  },
  {
    id: "zalvik-future-slot",
    name: "Future Zalvik Audio Engine (Reserved Slot)",
    developer: "Zalvik Open Ecosystem",
    role: "Future Slot",
    runtime: "SpeechSynthesisAdapter Contract",
    footprintMb: 0,
    languages: "English, Hindi, Code-Switched Hinglish",
    capabilities: ["Pluggable Adapter Contract", "Zero UI Refactor Needed"],
    commercialOk: true,
    license: "Reserved — Not yet trained or released",
    status: "Reserved Adapter Slot",
    notes: "Defined cleanly in backend/model_adapters.py so future open weights can plug straight into all apps and APIs.",
  },
];

export interface PlatformSupportRow {
  platform: string;
  target: string;
  status: "Verified on Host" | "Built in Simulator" | "Live Web PWA" | "Source & CI Ready";
  details: string;
}

export const PLATFORM_MATRIX: PlatformSupportRow[] = [
  {
    platform: "macOS (Apple Silicon)",
    target: "Native SwiftUI .app + arm64 DMG",
    status: "Verified on Host",
    details: "Swift 6 + MLX Metal GPU acceleration; ad-hoc signed bundle & verified SHA-256 DMG built on macOS M5.",
  },
  {
    platform: "iOS & iPadOS",
    target: "Native SwiftUI Companion App",
    status: "Built in Simulator",
    details: "Compiled cleanly for iOS Simulator via xcodebuild; pairs with Mac/Linux/Windows/Docker workers over LAN or Tailscale.",
  },
  {
    platform: "Web / Browser PWA",
    target: "Next.js 16 + Service Worker + REST API",
    status: "Live Web PWA",
    details: "Connects from desktop or mobile browsers to any running Zalvik local/LAN engine; supports Dark, Light & System themes.",
  },
  {
    platform: "Python Backend & LAN Worker",
    target: "FastAPI / Uvicorn + Headless Worker Node",
    status: "Verified on Host",
    details: "12/12 unit & e2e tests verified including OpenAI-compatible /v1/audio/* REST endpoints, rate limiting, and worker orchestration.",
  },
  {
    platform: "Windows 11 (x64 / GPU)",
    target: "PyInstaller Spec + Inno Setup + Companion",
    status: "Source & CI Ready",
    details: "Packaging scripts, launcher, and GitHub CI workflow authored; requires Windows host runner to produce signed EXE.",
  },
  {
    platform: "Linux (x86_64 / arm64)",
    target: "AppImage, .deb, Flatpak & systemd scripts",
    status: "Source & CI Ready",
    details: "Linux audio check, packaging manifests, and CI workflow authored; awaits Linux host build verification.",
  },
  {
    platform: "Android (Phones & Tablets)",
    target: "Kotlin Jetpack Compose Material 3",
    status: "Source & CI Ready",
    details: "Full Material 3 client source + adaptive Z-Waveform icons authored; requires Android SDK/Gradle runner for APK build.",
  },
  {
    platform: "Docker (CPU / CUDA / ROCm)",
    target: "Multi-accelerator Dockerfiles & Compose",
    status: "Source & CI Ready",
    details: "CPU, NVIDIA CUDA, and AMD ROCm Dockerfiles authored in docker/; requires container engine on target server.",
  },
];

export const WORKSPACES = [
  {
    name: "Home",
    subtitle: "Control center & instant resume",
    points: ["Recent renders & projects", "Model readiness & hardware telemetry", "Quick launch actions", "Zero-cloud local storage readout"],
  },
  {
    name: "Create",
    subtitle: "Speech, cloning & storytelling",
    points: ["Single & multi-speaker dialogue", "Authorized voice cloning + QC scorer", "Voice Design & preset gallery", "Audiobooks from .txt, .md, .docx, .epub, .pdf"],
  },
  {
    name: "Audio & Video",
    subtitle: "Dubbing, stems & mastering",
    points: ["Offline NLLB-200 video dubbing", "SRT/VTT captions & clip transcription", "FFT afftdn noise removal & STFT stems", "Audio trimmer, gain, fade & multi-track mixer"],
  },
  {
    name: "Library",
    subtitle: "Portable local assets",
    points: ["Saved voice clones (.npz)", "Audio file history & waveforms", "Pronunciation glossary rules", "Portable workspace/profile .zip backups"],
  },
  {
    name: "Infrastructure",
    subtitle: "Local API, CLI, SDK & LAN grid",
    points: ["OpenAI-compatible REST HTTP server", "Remote GPU/CPU worker node registration", "Model downloader & disk cache pruning", "Diagnostics & MCP configuration"],
  },
  {
    name: "Settings",
    subtitle: "Theme, memory & safety",
    points: ["Dark, Light & automatic system theme", "MLX precision & low-memory standby", "Consent enforcement & quality controls", "Offline signed DMG update verifier"],
  },
];
