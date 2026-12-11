"use client";

import { useState } from "react";

const TABS = [
  { id: "home-dark", label: "Home (Dark)", src: "/screenshots/macos-home-dark.png", caption: "Workstation overview, quick launch actions, hardware status, and recent projects in #0B1120 Slate Dark." },
  { id: "home-light", label: "Home (Light)", src: "/screenshots/macos-home-light.png", caption: "High-contrast #F8FAFC workstation mode automatically tracking macOS appearance or manual toggle." },
  { id: "create", label: "Create Studio", src: "/screenshots/macos-create-dark.png", caption: "Single & Multi-Speaker Dialogue editor, inline acoustic cues, personas, and pronunciation glossary." },
  { id: "audiobook", label: "Audiobooks", src: "/screenshots/macos-audiobook-dark.png", caption: "Document-to-Audio importer for .txt, .md, .docx, .epub, and .pdf manuscripts with per-chapter voice assignment." },
  { id: "dub", label: "Audio & Video", src: "/screenshots/macos-dub-dark.png", caption: "Offline NLLB-200 video dubbing, SRT/VTT subtitles, FFT noise removal, and STFT vocal stem separation." },
  { id: "infra", label: "Infrastructure", src: "/screenshots/macos-infra-dark.png", caption: "Local OpenAI-compatible HTTP server, LAN pairing token, remote worker registry, and cache controls." },
];

export default function ScreenshotGallery() {
  const [selected, setSelected] = useState(TABS[0].id);
  const current = TABS.find((t) => t.id === selected) ?? TABS[0];

  return (
    <div
      className="rounded-2xl border p-4 sm:p-6"
      style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
    >
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h3 className="text-base font-bold" style={{ color: "var(--text)" }}>
            Original Zalvik Voice Workstation
          </h3>
          <p className="text-xs" style={{ color: "var(--muted)" }}>
            {current.caption}
          </p>
        </div>

        <div className="flex flex-wrap gap-1.5">
          {TABS.map((t) => {
            const active = t.id === selected;
            return (
              <button
                key={t.id}
                type="button"
                onClick={() => setSelected(t.id)}
                className="rounded-lg border px-2.5 py-1 text-xs font-semibold transition"
                style={{
                  borderColor: active ? "var(--accent)" : "var(--border)",
                  backgroundColor: active ? "var(--elevated)" : "var(--bg2)",
                  color: active ? "var(--accent)" : "var(--muted)",
                }}
              >
                {t.label}
              </button>
            );
          })}
        </div>
      </div>

      <div
        className="mt-4 overflow-hidden rounded-xl border"
        style={{ borderColor: "var(--border)", backgroundColor: "var(--bg)" }}
      >
        <img
          src={current.src}
          alt={`Zalvik Voice macOS screenshot — ${current.label}`}
          className="h-auto w-full object-cover"
          loading="lazy"
        />
      </div>
    </div>
  );
}
