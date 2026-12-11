"use client";

import { useMemo, useState } from "react";
import { Check, Cpu, HardDrive, Layers, ShieldCheck } from "lucide-react";

type TierId = "fast" | "balanced" | "quality" | "max";

interface ModelPack {
  id: string;
  repoId: string;
  name: string;
  role: "TTS" | "ASR" | "Translation";
  sizeMb: number;
  commercialSafe: boolean;
  license: string;
  summary: string;
}

interface TierSpec {
  id: TierId;
  name: string;
  tagline: string;
  stepsLabel: string;
  unlocksModes: string[];
  modelIds: string[];
  recommendedFor: string;
  ramPeakLabel: string;
}

const MODELS: Record<string, ModelPack> = {
  "kitten-tts-mini": {
    id: "kitten-tts-mini",
    repoId: "KittenML/kitten-tts-mini-0.8",
    name: "KittenTTS Mini 0.8",
    role: "TTS",
    sizeMb: 78,
    commercialSafe: true,
    license: "Apache-2.0",
    summary: "8 preset voices running across CPU/ONNX with fast startup.",
  },
  "sherpa-whisper-tiny": {
    id: "sherpa-whisper-tiny",
    repoId: "csukuangfj/sherpa-onnx-whisper-tiny",
    name: "Whisper Tiny (ONNX)",
    role: "ASR",
    sizeMb: 245,
    commercialSafe: true,
    license: "MIT / Apache-2.0",
    summary: "Fast local speech recognition for voice prompts and quick captions.",
  },
  "omnivoice-mlx": {
    id: "omnivoice-mlx",
    repoId: "k2-fsa/OmniVoice",
    name: "OmniVoice 0.6B (Apple MLX)",
    role: "TTS",
    sizeMb: 3116,
    commercialSafe: false,
    license: "CC-BY-NC + Boson Higgs Tokenizer",
    summary: "Zero-shot voice cloning, voice design, and multilingual tags.",
  },
  "sherpa-parakeet-v3": {
    id: "sherpa-parakeet-v3",
    repoId: "csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8",
    name: "Parakeet TDT 0.6B v3",
    role: "ASR",
    sizeMb: 640,
    commercialSafe: true,
    license: "CC-BY-4.0 / Apache-2.0",
    summary: "Punctuated transcription across 25 languages.",
  },
  "faster-whisper-large-v3": {
    id: "faster-whisper-large-v3",
    repoId: "Systran/faster-whisper-large-v3",
    name: "Faster-Whisper Large-v3",
    role: "ASR",
    sizeMb: 2948,
    commercialSafe: true,
    license: "MIT",
    summary: "Studio word-level SRT/VTT subtitle accuracy.",
  },
  "nllb-200-600m": {
    id: "nllb-200-600m",
    repoId: "facebook/nllb-200-distilled-600M",
    name: "NLLB-200 Distilled 600M",
    role: "Translation",
    sizeMb: 2300,
    commercialSafe: false,
    license: "CC-BY-NC-4.0",
    summary: "Offline 200-language translation for A/V dubbing.",
  },
};

const TIERS: TierSpec[] = [
  {
    id: "fast",
    name: "Fast",
    tagline: "Commercial-safe essentials under 0.35 GB",
    stepsLabel: "KittenTTS ONNX + Whisper Tiny",
    unlocksModes: ["Fast"],
    modelIds: ["kitten-tts-mini", "sherpa-whisper-tiny"],
    recommendedFor: "Quick voiceovers & tight SSD budgets",
    ramPeakLabel: "~0.5 GB",
  },
  {
    id: "balanced",
    name: "Balanced",
    tagline: "Unlocks zero-shot Voice Cloning & Design",
    stepsLabel: "+ OmniVoice 0.6B (16-step)",
    unlocksModes: ["Fast", "Balanced"],
    modelIds: ["kitten-tts-mini", "sherpa-whisper-tiny", "omnivoice-mlx"],
    recommendedFor: "Daily creators & voice cloning workflows",
    ramPeakLabel: "~2.5 GB",
  },
  {
    id: "quality",
    name: "Quality",
    tagline: "Adds punctuated Parakeet v3 INT8 ASR",
    stepsLabel: "+ Parakeet TDT v3 (32-step Studio)",
    unlocksModes: ["Fast", "Balanced", "Quality"],
    modelIds: ["kitten-tts-mini", "sherpa-whisper-tiny", "omnivoice-mlx", "sherpa-parakeet-v3"],
    recommendedFor: "Recommended full voice workstation",
    ramPeakLabel: "~2.8 GB",
  },
  {
    id: "max",
    name: "Max",
    tagline: "Adds Whisper Large-v3 + 200-Language NLLB Dubbing",
    stepsLabel: "+ Whisper Large-v3 & NLLB-200 (40-step)",
    unlocksModes: ["Fast", "Balanced", "Quality", "Max"],
    modelIds: [
      "kitten-tts-mini",
      "sherpa-whisper-tiny",
      "omnivoice-mlx",
      "sherpa-parakeet-v3",
      "faster-whisper-large-v3",
      "nllb-200-600m",
    ],
    recommendedFor: "Full multilingual video dubbing & subtitling",
    ramPeakLabel: "~4.8 GB (staged)",
  },
];

export default function TierCalculator() {
  const [selectedTier, setSelectedTier] = useState<TierId>("quality");

  const activeSpec = useMemo(() => TIERS.find((t) => t.id === selectedTier)!, [selectedTier]);

  const totalGb = useMemo(() => {
    const mb = activeSpec.modelIds.reduce((sum, id) => sum + MODELS[id].sizeMb, 0);
    return (mb / 1024).toFixed(2);
  }, [activeSpec]);

  return (
    <div className="rounded-2xl border p-6" style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}>
      <div className="mb-5 flex flex-wrap items-center justify-between gap-4">
        <div>
          <span className="inline-flex items-center gap-1.5 text-xs font-semibold uppercase tracking-wider" style={{ color: "var(--accent)" }}>
            <Layers className="h-3.5 w-3.5" /> Cumulative Capability Tier Planner
          </span>
          <h3 className="mt-1 text-xl font-semibold">Pick your model footprint</h3>
        </div>
        <div className="flex flex-wrap gap-2">
          {TIERS.map((tier) => {
            const active = tier.id === selectedTier;
            return (
              <button
                key={tier.id}
                type="button"
                onClick={() => setSelectedTier(tier.id)}
                className="rounded-lg border px-3.5 py-2 text-sm font-medium transition"
                style={{
                  backgroundColor: active ? "var(--elevated)" : "var(--bg2)",
                  borderColor: active ? "var(--accent)" : "var(--border)",
                  color: active ? "var(--accent)" : "var(--muted)",
                }}
              >
                {tier.name}
              </button>
            );
          })}
        </div>
      </div>

      <div className="grid gap-3 sm:grid-cols-4">
        <div className="rounded-xl border p-3.5" style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}>
          <div className="flex items-center gap-1.5 text-xs" style={{ color: "var(--muted)" }}>
            <HardDrive className="h-3.5 w-3.5" style={{ color: "var(--accent)" }} /> Disk Footprint
          </div>
          <div className="mt-1 text-xl font-bold">{totalGb} GB</div>
        </div>
        <div className="rounded-xl border p-3.5" style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}>
          <div className="flex items-center gap-1.5 text-xs" style={{ color: "var(--muted)" }}>
            <Cpu className="h-3.5 w-3.5" style={{ color: "var(--accent2)" }} /> Est. Peak RAM
          </div>
          <div className="mt-1 text-xl font-bold">{activeSpec.ramPeakLabel}</div>
        </div>
        <div className="rounded-xl border p-3.5" style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}>
          <div className="text-xs" style={{ color: "var(--muted)" }}>Unlocks Modes</div>
          <div className="mt-1 text-sm font-semibold">{activeSpec.unlocksModes.join(" · ")}</div>
        </div>
        <div className="rounded-xl border p-3.5" style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}>
          <div className="flex items-center gap-1.5 text-xs" style={{ color: "var(--muted)" }}>
            <ShieldCheck className="h-3.5 w-3.5" style={{ color: "var(--success)" }} /> Target Profile
          </div>
          <div className="mt-1 text-xs font-medium">{activeSpec.recommendedFor}</div>
        </div>
      </div>

      <div className="mt-4 grid gap-2.5 sm:grid-cols-2 lg:grid-cols-3">
        {activeSpec.modelIds.map((id) => {
          const m = MODELS[id];
          return (
            <div key={id} className="rounded-xl border p-3.5" style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}>
              <div className="flex items-center justify-between gap-2">
                <span className="flex items-center gap-1.5 text-sm font-semibold">
                  <Check className="h-3.5 w-3.5" style={{ color: "var(--accent)" }} />
                  {m.name}
                </span>
                <span className="font-mono text-xs" style={{ color: "var(--muted)" }}>
                  {m.sizeMb >= 1024 ? `${(m.sizeMb / 1024).toFixed(2)} GB` : `${m.sizeMb} MB`}
                </span>
              </div>
              <p className="mt-1 text-xs" style={{ color: "var(--muted)" }}>
                {m.summary}
              </p>
              <div className="mt-2 font-mono text-[11px]" style={{ color: "var(--accent2)" }}>
                {m.license}
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
}
