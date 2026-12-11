import type { Metadata } from "next";
import { GitPullRequest, HelpCircle, Scale, ShieldAlert } from "lucide-react";

export const metadata: Metadata = {
  title: "Community, Security & Roadmap",
  description:
    "Contributing to Zalvik Voice under GNU AGPL-3.0, security disclosure policy, offline privacy threat model, changelog, and milestone roadmap.",
};

export default function CommunityPage() {
  return (
    <div className="mx-auto max-w-6xl space-y-10 px-4 py-10 sm:px-6">
      <div className="space-y-2">
        <h1 className="text-3xl font-extrabold tracking-tight sm:text-4xl" style={{ color: "var(--text)" }}>
          Open-Source Governance, Security &amp; Community
        </h1>
        <p className="max-w-3xl text-sm sm:text-base" style={{ color: "var(--muted)" }}>
          Transparent licensing, ethical voice cloning safeguards, reproducible verification, and community workflows.
        </p>
      </div>

      <div className="grid gap-4 md:grid-cols-2">
        <section
          className="rounded-2xl border p-6 space-y-3"
          style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
        >
          <h2 className="flex items-center gap-2 text-lg font-bold" style={{ color: "var(--text)" }}>
            <Scale className="h-5 w-5" style={{ color: "var(--accent)" }} />
            GNU AGPL-3.0 + Upstream Attribution
          </h2>
          <p className="text-xs leading-relaxed" style={{ color: "var(--muted)" }}>
            All original Zalvik Voice applications, workers, SDKs, CLI, and documentation are licensed under GNU Affero
            General Public License v3.0 (AGPL-3.0). Upstream weights keep their original licenses (Apache-2.0, MIT,
            CC-BY-4.0, CC-BY-NC) as recorded verbatim in NOTICE and THIRD_PARTY_NOTICES.md.
          </p>
        </section>

        <section
          className="rounded-2xl border p-6 space-y-3"
          style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
        >
          <h2 className="flex items-center gap-2 text-lg font-bold" style={{ color: "var(--text)" }}>
            <ShieldAlert className="h-5 w-5" style={{ color: "var(--accent2)" }} />
            Security &amp; Ethical Safeguards
          </h2>
          <ul className="space-y-1.5 text-xs leading-relaxed" style={{ color: "var(--muted)" }}>
            <li>• Explicit speaker authorization consent checkbox enforced prior to encoding voice clone embeddings.</li>
            <li>• Local-first storage inside ~/Library/Application Support/ZalvikVoice with zip-slip safe backup archival.</li>
            <li>• FastAPI REST server includes optional Bearer auth, per-IP RPM limiter, 100 MB upload guard, and nosniff headers.</li>
            <li>• Safe declarative JSON workflows forbid shell commands; pickle weights flagged by safety audit.</li>
          </ul>
        </section>
      </div>

      <section
        className="rounded-2xl border p-6 space-y-4"
        style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
      >
        <h2 className="flex items-center gap-2 text-lg font-bold" style={{ color: "var(--text)" }}>
          <GitPullRequest className="h-5 w-5" style={{ color: "var(--accent)" }} />
          Milestone Roadmap
        </h2>
        <div className="grid gap-3 sm:grid-cols-3 text-xs">
          {[
            {
              stage: "v1.0.0 — Foundation",
              status: "Current Local Release",
              items: [
                "macOS Apple Silicon app + DMG verified",
                "6 workspaces, Hinglish/SSML, DOCX/EPUB/PDF import",
                "OpenAI-compatible REST API, Python/TS SDKs, CLI, MCP, Web PWA",
              ],
            },
            {
              stage: "CI Runner Validation",
              status: "Next Platform Milestone",
              items: [
                "Execute GitHub CI workflows on native Windows, Linux & Android runners",
                "Publish signed cross-platform desktop installers & Android APKs",
                "Verify CUDA & ROCm Docker containers on GPU nodes",
              ],
            },
            {
              stage: "Future Open Weights",
              status: "Adapter Slot Ready",
              items: [
                "Reserved SpeechSynthesisAdapter contract ready for Zalvik-trained weights",
                "Streaming WebSocket audio output chunks across mobile/web clients",
              ],
            },
          ].map((col) => (
            <div key={col.stage} className="rounded-xl border p-4" style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}>
              <div className="font-mono text-[10px]" style={{ color: "var(--accent)" }}>{col.status}</div>
              <h3 className="mt-0.5 text-sm font-bold" style={{ color: "var(--text)" }}>{col.stage}</h3>
              <ul className="mt-2 space-y-1" style={{ color: "var(--muted)" }}>
                {col.items.map((x) => (
                  <li key={x}>• {x}</li>
                ))}
              </ul>
            </div>
          ))}
        </div>
      </section>

      <section
        className="rounded-2xl border p-6 space-y-4"
        style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
      >
        <h2 className="flex items-center gap-2 text-lg font-bold" style={{ color: "var(--text)" }}>
          <HelpCircle className="h-5 w-5" style={{ color: "var(--accent)" }} />
          Frequently Asked Questions
        </h2>
        <div className="grid gap-4 md:grid-cols-2 text-xs leading-relaxed">
          {[
            {
              q: "Does Zalvik Voice phone home or track usage?",
              a: "No. After local model weights are downloaded from Hugging Face into ~/.cache/huggingface/hub/, all synthesis, cloning, transcription, dubbing, and editing run offline.",
            },
            {
              q: "Which voices can I use safely in commercial client work?",
              a: "Select Apache-2.0 KittenTTS Mini voices alongside MIT/Apache ASR models (Parakeet TDT v3, Faster-Whisper). OmniVoice 0.6B weights carry CC-BY-NC upstream terms.",
            },
            {
              q: "Can my phone or browser trigger my Mac/Linux GPU remotely?",
              a: "Yes. Enable Infrastructure -> Local API on your workstation with a Bearer token and connect from the iOS app, Android app, or this Web PWA on the same LAN or Tailscale mesh.",
            },
            {
              q: "How do I audit or inspect the codebase before building?",
              a: "Run scripts/license_audit.py and python3 -m unittest on backend/tests/. Full source, Swift UI, SDKs, Dockerfiles, and packaging scripts live directly in the repository.",
            },
          ].map((faq) => (
            <div key={faq.q} className="rounded-xl border p-4" style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}>
              <h3 className="font-bold" style={{ color: "var(--text)" }}>{faq.q}</h3>
              <p className="mt-1.5" style={{ color: "var(--muted)" }}>{faq.a}</p>
            </div>
          ))}
        </div>
      </section>
    </div>
  );
}
