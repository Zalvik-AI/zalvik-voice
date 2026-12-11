"use client";

import { useState } from "react";
import { BookOpen, Search, Terminal } from "lucide-react";

const DOC_SECTIONS = [
  {
    id: "quickstart",
    group: "Getting Started",
    title: "Quick Start on macOS & Source Installation",
    summary: "Install models locally, run the Python worker + SwiftUI workstation, and verify checksums.",
    body: [
      "Clone the repository and activate or create a Python 3.11+ virtual environment with backend/requirements.txt installed (MLX + mlx-audio + omnivoice on Apple Silicon; kittentts + sherpa-onnx + fastapi + uvicorn + scipy across platforms).",
      "On Apple Silicon macOS 14+, run bash ./scripts/build_app.sh && bash ./scripts/package_dmg.sh to compile the ad-hoc signed bundle at dist/Zalvik Voice.app and verifiable installer at dist/Zalvik-Voice-1.0.0-arm64.dmg.",
      "Zalvik Voice runs completely offline once Hugging Face weights are cached inside ~/.cache/huggingface/hub/.",
    ],
    code: `cd ZalvikVoice
bash ./scripts/build_app.sh
bash ./scripts/package_dmg.sh
shasum -a 256 dist/Zalvik-Voice-1.0.0-arm64.dmg`,
  },
  {
    id: "workflows",
    group: "User Guide",
    title: "Voice Cloning Consent, SSML/Hinglish & Audiobooks",
    summary: "Authorized voice cloning with Check Clone QC, English/Hindi/Hinglish cues, and Document-to-Audio import.",
    body: [
      "Voice Cloning requires explicit owner-consent acknowledgment before encoding clean 3–15s acoustic prompts (.npz). Use Check Clone QC (backend score_reference_quality) to verify SNR, speech activity, and zero clipping.",
      "Create Studio automatically normalizes English acronyms, Devanagari dandas, and safe SSML tags (<speak>, <break time='400ms'/>, <prosody rate='...'>, <say-as>).",
      "Audiobook & Batch imports .txt, .md, .docx, .epub, and .pdf files via document_importer.py and splits chapters cleanly for multi-voice rendering.",
    ],
    code: `<speak>
  <prosody rate="medium">Namaste creators!</prosody>
  <break time="400ms"/>
  Local <say-as interpret-as="spell-out">GPU</say-as> audio, status <say-as interpret-as="digits">200</say-as>.
</speak>`,
  },
  {
    id: "rest-api",
    group: "Developer Guide",
    title: "OpenAI-Compatible Local & LAN REST Server",
    summary: "Serve /v1/audio/speech, /v1/audio/transcriptions, /v1/audio/quality, /v1/documents/extract, and /v1/adapters.",
    body: [
      "Start the FastAPI/Uvicorn REST engine from Infrastructure -> Local API or headlessly with python3 backend/worker_node.py.",
      "Optional Bearer authentication protects LAN/Tailscale exposure while per-IP rate limiting (ZALVIK_RATE_LIMIT_RPM) and a 100 MB upload guard prevent local abuse.",
      "Every response includes X-Content-Type-Options: nosniff.",
    ],
    code: `curl -sS http://127.0.0.1:8765/v1/audio/speech \\
  -H "Authorization: Bearer YOUR_TOKEN" \\
  -H "Content-Type: application/json" \\
  -d '{"model":"omnivoice-mlx","input":"Hello offline workstation.","voice":"kitten:Jasper","response_format":"wav"}' \\
  --output speech.wav`,
  },
  {
    id: "sdks",
    group: "Developer Guide",
    title: "Zero-Dependency Python & TypeScript SDKs",
    summary: "Integrate local speech synthesis, transcription, and noise removal with packages/sdk/python and packages/sdk/js.",
    body: [
      "packages/sdk/python provides synchronous ZalvikClient using only Python stdlib urllib/json/pathlib — no extra pip packages required.",
      "packages/sdk/js exports typed ESM ZalvikClient using native browser/Node 20+ fetch & FormData.",
    ],
    code: `from zalvik_voice import ZalvikClient

client = ZalvikClient("http://127.0.0.1:8765", api_key="...")
client.speak("Clean local narration.", voice="kitten:Jasper", out_path="out.wav")
text = client.transcribe("meeting.wav")["text"]`,
  },
  {
    id: "cli-mcp",
    group: "Developer Guide",
    title: "CLI Tool & Model Context Protocol (MCP)",
    summary: "Run scripts/zalvik_cli.py from terminal scripts or connect agents to backend/mcp_server.py.",
    body: [
      "scripts/zalvik_cli.py exposes health, models, voices, devices, speak, transcribe, and denoise commands.",
      "backend/mcp_server.py starts a stdio JSON-RPC MCP server letting desktop IDE assistants synthesize speech or transcribe media locally.",
    ],
    code: `python3 scripts/zalvik_cli.py speak "Status report ready." -v kitten:Jasper --format mp3 -o report.mp3`,
  },
  {
    id: "troubleshooting",
    group: "Troubleshooting",
    title: "Bundle Signature, Python Environment & Memory Standby",
    summary: "Common fixes for Apple Silicon memory limits, Python venv paths, and gatekeeper warnings.",
    body: [
      "Zalvik Voice runs the worker with python -B (PYTHONDONTWRITEBYTECODE=1) so signed app bundles stay unmodified inside /Applications.",
      "If unified RAM exceeds pressure thresholds on 8–16 GB systems, enable Low-Memory Standby in Settings to auto-unload OmniVoice weights before running NLLB-200 or large ASR transcription.",
      "Unsigned developer builds created with ad-hoc codesign may trigger macOS quarantine on another Mac until opened via System Settings -> Privacy & Security or rebuilt from source.",
    ],
    code: `codesign --verify --deep --strict "dist/Zalvik Voice.app"`,
  },
];

export default function DocsDirectoryClient() {
  const [query, setQuery] = useState("");
  const q = query.trim().toLowerCase();
  const visible = DOC_SECTIONS.filter((s) => {
    if (!q) return true;
    return `${s.group} ${s.title} ${s.summary} ${s.body.join(" ")} ${s.code}`.toLowerCase().includes(q);
  });

  return (
    <div className="space-y-6">
      <div
        className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border p-4"
        style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
      >
        <div className="flex flex-wrap gap-2">
          {DOC_SECTIONS.map((s) => (
            <a
              key={s.id}
              href={`#${s.id}`}
              className="rounded-lg border px-2.5 py-1 text-xs font-medium"
              style={{ borderColor: "var(--border)", backgroundColor: "var(--bg2)", color: "var(--text)" }}
            >
              {s.group}: {s.id}
            </a>
          ))}
        </div>
        <div className="relative">
          <Search className="pointer-events-none absolute left-2.5 top-2.5 h-3.5 w-3.5" style={{ color: "var(--muted)" }} />
          <input
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder="Search docs, API, CLI..."
            className="w-60 rounded-lg border py-1.5 pl-8 pr-3 text-xs"
            style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)", color: "var(--text)" }}
          />
        </div>
      </div>

      <div className="space-y-5">
        {visible.map((sec) => (
          <article
            key={sec.id}
            id={sec.id}
            className="scroll-mt-24 rounded-2xl border p-6"
            style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
          >
            <div className="flex items-center gap-2 text-xs font-semibold" style={{ color: "var(--accent)" }}>
              <BookOpen className="h-3.5 w-3.5" />
              {sec.group}
            </div>
            <h2 className="mt-1 text-xl font-bold" style={{ color: "var(--text)" }}>
              {sec.title}
            </h2>
            <p className="mt-1 text-sm" style={{ color: "var(--muted)" }}>
              {sec.summary}
            </p>
            <ul className="mt-4 space-y-2 text-xs leading-relaxed sm:text-sm" style={{ color: "var(--text)" }}>
              {sec.body.map((p, idx) => (
                <li key={idx} className="flex gap-2">
                  <span style={{ color: "var(--accent)" }}>•</span>
                  <span>{p}</span>
                </li>
              ))}
            </ul>
            <div
              className="mt-4 overflow-x-auto rounded-xl border p-4 font-mono text-xs"
              style={{ backgroundColor: "var(--bg)", borderColor: "var(--border)", color: "var(--accent2)" }}
            >
              <div className="mb-1.5 flex items-center gap-1.5 text-[10px] uppercase tracking-wider" style={{ color: "var(--muted)" }}>
                <Terminal className="h-3 w-3" /> Command / Snippet
              </div>
              <pre className="whitespace-pre-wrap">{sec.code}</pre>
            </div>
          </article>
        ))}
      </div>
    </div>
  );
}
