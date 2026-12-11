import type { Metadata } from "next";
import DocsDirectoryClient from "@/components/DocsDirectoryClient";

export const metadata: Metadata = {
  title: "Documentation, REST API & SDKs",
  description:
    "Quick start guide, voice cloning QC, audiobook document import, OpenAI-compatible HTTP REST API, Python/TypeScript SDKs, CLI, and MCP server.",
};

export default function DocsPage() {
  return (
    <div className="mx-auto max-w-6xl space-y-8 px-4 py-10 sm:px-6">
      <div className="space-y-2">
        <h1 className="text-3xl font-extrabold tracking-tight sm:text-4xl" style={{ color: "var(--text)" }}>
          Documentation &amp; Developer Ecosystem
        </h1>
        <p className="max-w-3xl text-sm sm:text-base" style={{ color: "var(--muted)" }}>
          Every documented CLI command, API endpoint, SDK call, and build workflow below corresponds directly to verified
          implementations in the Zalvik Voice codebase.
        </p>
      </div>

      <DocsDirectoryClient />
    </div>
  );
}
