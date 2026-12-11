"use client";

import { useEffect, useState } from "react";
import { Check, Copy, Cpu, HardDriveDownload, ShieldCheck } from "lucide-react";

interface ReleaseData {
  version: string;
  published_at: string;
  min_macos: string;
  dmg_url: string;
  sha256: string;
}

export default function OsDownloadDetector({ release, downloadEnabled }: { release: ReleaseData; downloadEnabled: boolean }) {
  const [detectedOs, setDetectedOs] = useState<string>("macOS (Apple Silicon arm64)");
  const [copied, setCopied] = useState(false);

  useEffect(() => {
    const ua = navigator.userAgent.toLowerCase();
    if (ua.includes("iphone") || ua.includes("ipad")) {
      setDetectedOs("iOS / iPadOS Companion");
    } else if (ua.includes("android")) {
      setDetectedOs("Android Mobile App (Source Ready)");
    } else if (ua.includes("win")) {
      setDetectedOs("Windows 11 x64 (Source & CI Ready)");
    } else if (ua.includes("linux")) {
      setDetectedOs("Linux Workstation (Source & CI Ready)");
    } else {
      setDetectedOs("macOS (Apple Silicon arm64)");
    }
  }, []);

  function copyHash() {
    navigator.clipboard?.writeText(release.sha256).then(() => {
      setCopied(true);
      setTimeout(() => setCopied(false), 1800);
    });
  }

  return (
    <div
      className="rounded-2xl border p-6"
      style={{ backgroundColor: "var(--surface)", borderColor: "var(--accent)" }}
    >
      <div className="flex flex-wrap items-start justify-between gap-4">
        <div className="space-y-1.5">
          <div className="inline-flex items-center gap-2 rounded-full border px-3 py-1 text-xs font-semibold" style={{ borderColor: "var(--border)", backgroundColor: "var(--bg2)", color: "var(--accent)" }}>
            <Cpu className="h-3.5 w-3.5" />
            Detected System: {detectedOs}
          </div>
          <h2 className="text-2xl font-bold tracking-tight" style={{ color: "var(--text)" }}>
            Zalvik Voice v{release.version} · macOS Apple Silicon Build
          </h2>
          <p className="max-w-2xl text-sm" style={{ color: "var(--muted)" }}>
            The local preview artifact targets Apple Silicon with macOS {release.min_macos} or later. The app bundle
            is ad-hoc signed and has no Apple notarization. The checksum below describes the local artifact.
          </p>
        </div>

        <a
          href={downloadEnabled ? release.dmg_url : "/workstation"}
          className="inline-flex items-center gap-2 rounded-xl px-4 py-2.5 text-sm font-semibold"
          style={{ backgroundColor: "var(--accent)", color: "var(--accent-fg)" }}
        >
          <HardDriveDownload className="h-4 w-4" />
          {downloadEnabled ? "Download macOS arm64 DMG" : "Open Browser Workstation"}
        </a>
      </div>

      <div
        className="mt-5 rounded-xl border p-4 font-mono text-xs"
        style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}
      >
        <div className="flex flex-wrap items-center justify-between gap-2">
          <span className="flex items-center gap-1.5 font-semibold" style={{ color: "var(--text)" }}>
            <ShieldCheck className="h-4 w-4" style={{ color: "var(--accent)" }} />
            Local macOS DMG SHA-256 (`Zalvik-Voice-{release.version}-arm64.dmg`)
          </span>
          <button
            type="button"
            onClick={copyHash}
            className="inline-flex items-center gap-1.5 rounded-md border px-2.5 py-1 text-[11px]"
            style={{ borderColor: "var(--border)", backgroundColor: "var(--surface)", color: "var(--accent)" }}
          >
            {copied ? <Check className="h-3.5 w-3.5" /> : <Copy className="h-3.5 w-3.5" />}
            {copied ? "Copied" : "Copy SHA-256"}
          </button>
        </div>
        <p className="mt-2 break-all" style={{ color: "var(--accent2)" }}>
          {release.sha256}
        </p>
        <p className="mt-2 text-[11px]" style={{ color: "var(--muted)" }}>
          Verify locally: `shasum -a 256 dist/Zalvik-Voice-{release.version}-arm64.dmg`
        </p>
      </div>
    </div>
  );
}
