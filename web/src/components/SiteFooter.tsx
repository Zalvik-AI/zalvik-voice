import Link from "next/link";
import ZLogoMark from "./ZLogoMark";

export default function SiteFooter() {
  return (
    <footer className="mt-20 border-t py-12" style={{ borderColor: "var(--border)", backgroundColor: "var(--bg2)" }}>
      <div className="mx-auto grid max-w-6xl gap-8 px-4 sm:grid-cols-4 sm:px-6">
        <div className="sm:col-span-2 space-y-3">
          <div className="flex items-center gap-2.5">
            <ZLogoMark size={28} />
            <span className="text-sm font-bold" style={{ color: "var(--text)" }}>
              Zalvik Voice
            </span>
            <span
              className="rounded-full border px-2 py-0.5 font-mono text-[10px]"
              style={{ borderColor: "var(--border)", color: "var(--accent)" }}
            >
              GNU AGPL-3.0
            </span>
          </div>
          <p className="max-w-md text-xs leading-relaxed" style={{ color: "var(--muted)" }}>
            100% local-first open-source AI speech synthesis, voice cloning, stem separation, transcription, and offline
            video dubbing. Original application source is licensed under GNU AGPL-3.0; upstream model weights remain
            governed by their respective open licenses.
          </p>
          <p className="font-mono text-[11px]" style={{ color: "var(--muted)" }}>
            Privacy Policy: Zero telemetry · Zero analytics cookies · Zero cloud audio uploads.
          </p>
        </div>

        <div className="space-y-2 text-xs">
          <h3 className="font-semibold uppercase tracking-wider" style={{ color: "var(--text)" }}>
            Product
          </h3>
          <ul className="space-y-1.5" style={{ color: "var(--muted)" }}>
            <li><Link href="/workstation" className="hover:underline">Browser Workstation PWA</Link></li>
            <li><Link href="/downloads" className="hover:underline">Installers &amp; SHA-256</Link></li>
            <li><Link href="/models" className="hover:underline">Model &amp; License Directory</Link></li>
            <li><Link href="/benchmarks" className="hover:underline">Apple M5 Benchmarks</Link></li>
          </ul>
        </div>

        <div className="space-y-2 text-xs">
          <h3 className="font-semibold uppercase tracking-wider" style={{ color: "var(--text)" }}>
            Developers &amp; Project
          </h3>
          <ul className="space-y-1.5" style={{ color: "var(--muted)" }}>
            <li><Link href="/docs" className="hover:underline">REST API, Python &amp; TS SDK</Link></li>
            <li><Link href="/docs#cli-mcp" className="hover:underline">CLI &amp; MCP Server</Link></li>
            <li><Link href="/community" className="hover:underline">Security &amp; Threat Model</Link></li>
            <li><Link href="/releases.json" className="hover:underline">Release Feed JSON</Link></li>
          </ul>
        </div>
      </div>

      <div
        className="mx-auto mt-10 flex max-w-6xl flex-wrap items-center justify-between gap-3 border-t px-4 pt-6 text-[11px] sm:px-6"
        style={{ borderColor: "var(--border)", color: "var(--muted)" }}
      >
        <span>Zalvik Open Ecosystem · Built cleanly without lock-in, subscriptions, or telemetry.</span>
        <span>Third-party weights &amp; runtime attributions preserved in NOTICE and /models.</span>
      </div>
    </footer>
  );
}
