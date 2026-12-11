import type { Metadata } from "next";
import Link from "next/link";
import OsDownloadDetector from "@/components/OsDownloadDetector";
import { PLATFORM_MATRIX, PUBLIC_DOWNLOAD_ENABLED, RELEASE_INFO } from "@/data/siteData";

export const metadata: Metadata = {
  title: "Downloads & Installers",
  description:
    "Check the Zalvik Voice macOS preview, installer availability, and platform build status.",
};

export default function DownloadsPage() {
  return (
    <div className="mx-auto max-w-6xl space-y-10 px-4 py-10 sm:px-6">
      <div className="space-y-2">
        <h1 className="text-3xl font-extrabold tracking-tight sm:text-4xl" style={{ color: "var(--text)" }}>
          Downloads &amp; Build Verification
        </h1>
        <p className="max-w-3xl text-sm sm:text-base" style={{ color: "var(--muted)" }}>
          {PUBLIC_DOWNLOAD_ENABLED
            ? "The Apple Silicon developer preview is available on GitHub. Verify the installer checksum before use."
            : "The public macOS installer is currently unavailable. You can open the browser workstation or review the Apple Silicon preview build below."}
        </p>
      </div>

      <OsDownloadDetector release={RELEASE_INFO} downloadEnabled={PUBLIC_DOWNLOAD_ENABLED} />

      <div className="grid gap-4 md:grid-cols-2">
        {PLATFORM_MATRIX.map((p) => (
          <div
            key={p.platform}
            className="rounded-2xl border p-5"
            style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
          >
            <div className="flex items-center justify-between gap-2">
              <h2 className="text-base font-bold" style={{ color: "var(--text)" }}>
                {p.platform}
              </h2>
              <span
                className="rounded-full border px-2.5 py-0.5 font-mono text-[10px] font-semibold"
                style={{
                  borderColor: p.status === "Verified on Host" ? "var(--accent)" : "var(--border)",
                  backgroundColor: "var(--bg2)",
                  color: p.status === "Verified on Host" ? "var(--accent)" : "var(--accent2)",
                }}
              >
                {p.status}
              </span>
            </div>
            <p className="mt-1 font-mono text-xs" style={{ color: "var(--accent2)" }}>
              {p.target}
            </p>
            <p className="mt-2 text-xs leading-relaxed" style={{ color: "var(--muted)" }}>
              {p.details}
            </p>
          </div>
        ))}
      </div>

      <div
        className="rounded-2xl border p-6 space-y-4"
        style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
      >
        <h2 className="text-lg font-bold" style={{ color: "var(--text)" }}>
          v{RELEASE_INFO.version} Release Highlights
        </h2>
        <ul className="space-y-2 text-xs leading-relaxed sm:text-sm" style={{ color: "var(--muted)" }}>
          {RELEASE_INFO.notes.map((n, i) => (
            <li key={i} className="flex gap-2">
              <span style={{ color: "var(--accent)" }}>•</span>
              <span>{n}</span>
            </li>
          ))}
        </ul>
        <div className="pt-2">
          <Link href="/releases.json" className="font-mono text-xs hover:underline" style={{ color: "var(--accent)" }}>
            Inspect /releases.json update manifest &rarr;
          </Link>
        </div>
      </div>
    </div>
  );
}
