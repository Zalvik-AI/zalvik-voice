import type { Metadata } from "next";
import ModelsDirectoryClient from "@/components/ModelsDirectoryClient";
import { MODEL_CATALOG } from "@/data/siteData";

export const metadata: Metadata = {
  title: "Model & Adapter Directory",
  description:
    "Inspect every local speech synthesis, voice cloning, speech recognition, and offline translation model supported by Zalvik Voice, with explicit license status.",
};

export default function ModelsPage() {
  return (
    <div className="mx-auto max-w-6xl space-y-8 px-4 py-10 sm:px-6">
      <div className="space-y-2">
        <h1 className="text-3xl font-extrabold tracking-tight sm:text-4xl" style={{ color: "var(--text)" }}>
          Open-Weight Model &amp; Adapter Catalog
        </h1>
        <p className="max-w-3xl text-sm sm:text-base" style={{ color: "var(--muted)" }}>
          Filter local engines by role or upstream commercial-use compatibility. Application orchestration runs under GNU
          AGPL-3.0; third-party model weights always retain their original upstream licenses.
        </p>
      </div>

      <ModelsDirectoryClient models={MODEL_CATALOG} />
    </div>
  );
}
