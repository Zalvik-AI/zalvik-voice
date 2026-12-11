import type { Metadata } from "next";
import Link from "next/link";
import { ArrowLeft, Terminal } from "lucide-react";
import WebWorkstationClient from "@/components/WebWorkstationClient";

export const metadata: Metadata = {
  title: "Browser Workstation PWA",
  description:
    "Connect your browser directly to a running local macOS, Windows, Linux, or Docker Zalvik Voice worker over localhost or LAN.",
};

export default function WorkstationPage() {
  return (
    <div className="mx-auto max-w-6xl space-y-8 px-4 py-10 sm:px-6">
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <Link href="/" className="inline-flex items-center gap-1.5 text-xs font-semibold hover:underline" style={{ color: "var(--accent)" }}>
            <ArrowLeft className="h-3.5 w-3.5" /> Back to Overview
          </Link>
          <h1 className="mt-2 text-3xl font-extrabold tracking-tight" style={{ color: "var(--text)" }}>
            Zalvik Voice Browser Workstation
          </h1>
          <p className="mt-1 max-w-2xl text-sm" style={{ color: "var(--muted)" }}>
            Synthesize speech, inspect hardware telemetry, transcribe files, and denoise clips directly from Chromium,
            Safari, Firefox, or mobile PWA against your local HTTP engine.
          </p>
        </div>

        <Link
          href="/docs#rest-api"
          className="inline-flex items-center gap-2 rounded-xl border px-4 py-2 text-xs font-semibold"
          style={{ borderColor: "var(--border)", backgroundColor: "var(--surface)", color: "var(--text)" }}
        >
          <Terminal className="h-3.5 w-3.5" style={{ color: "var(--accent2)" }} />
          Enable Local HTTP Engine
        </Link>
      </div>

      <WebWorkstationClient />
    </div>
  );
}
