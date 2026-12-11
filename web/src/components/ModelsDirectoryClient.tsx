"use client";

import { useState } from "react";
import { Search } from "lucide-react";
import type { ModelCatalogEntry } from "@/data/siteData";

const ROLES = ["All", "TTS Synthesis", "Speech Recognition (ASR)", "Translation", "Future Slot"] as const;

export default function ModelsDirectoryClient({ models }: { models: ModelCatalogEntry[] }) {
  const [roleFilter, setRoleFilter] = useState<string>("All");
  const [commercialOnly, setCommercialOnly] = useState(false);
  const [query, setQuery] = useState("");

  const q = query.trim().toLowerCase();
  const filtered = models.filter((m) => {
    if (roleFilter !== "All" && m.role !== roleFilter) return false;
    if (commercialOnly && !m.commercialOk) return false;
    if (q) {
      const hay = `${m.id} ${m.name} ${m.developer} ${m.languages} ${m.license} ${m.notes}`.toLowerCase();
      if (!hay.includes(q)) return false;
    }
    return true;
  });

  return (
    <div className="space-y-6">
      <div
        className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border p-4"
        style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
      >
        <div className="flex flex-wrap items-center gap-1.5">
          {ROLES.map((r) => {
            const active = roleFilter === r;
            return (
              <button
                key={r}
                type="button"
                onClick={() => setRoleFilter(r)}
                className="rounded-lg border px-3 py-1.5 text-xs font-semibold"
                style={{
                  borderColor: active ? "var(--accent)" : "var(--border)",
                  backgroundColor: active ? "var(--elevated)" : "var(--bg2)",
                  color: active ? "var(--accent)" : "var(--muted)",
                }}
              >
                {r}
              </button>
            );
          })}
        </div>

        <div className="flex flex-wrap items-center gap-3">
          <label className="flex cursor-pointer items-center gap-2 text-xs font-medium" style={{ color: "var(--text)" }}>
            <input
              type="checkbox"
              checked={commercialOnly}
              onChange={(e) => setCommercialOnly(e.target.checked)}
              className="accent-[var(--accent)]"
            />
            Commercial-OK Only
          </label>
          <div className="relative">
            <Search className="pointer-events-none absolute left-2.5 top-2.5 h-3.5 w-3.5" style={{ color: "var(--muted)" }} />
            <input
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder="Filter models or licenses..."
              className="w-56 rounded-lg border py-1.5 pl-8 pr-3 text-xs"
              style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)", color: "var(--text)" }}
            />
          </div>
        </div>
      </div>

      <div className="grid gap-4 md:grid-cols-2">
        {filtered.map((m) => (
          <div
            key={m.id}
            className="flex flex-col justify-between rounded-2xl border p-5"
            style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
          >
            <div>
              <div className="flex flex-wrap items-start justify-between gap-2">
                <div>
                  <span className="font-mono text-[11px]" style={{ color: "var(--accent2)" }}>
                    {m.role} · {m.runtime}
                  </span>
                  <h3 className="mt-0.5 text-base font-bold" style={{ color: "var(--text)" }}>
                    {m.name}
                  </h3>
                </div>
                <span
                  className="rounded-full border px-2.5 py-0.5 text-[10px] font-semibold"
                  style={{
                    borderColor: m.commercialOk ? "var(--accent)" : "var(--border)",
                    backgroundColor: "var(--bg2)",
                    color: m.commercialOk ? "var(--accent)" : "var(--muted)",
                  }}
                >
                  {m.commercialOk ? "Commercial OK" : "Check Non-Commercial Weights"}
                </span>
              </div>

              <p className="mt-2.5 text-xs leading-relaxed" style={{ color: "var(--muted)" }}>
                {m.notes}
              </p>

              <div className="mt-3 flex flex-wrap gap-1.5">
                {m.capabilities.map((cap) => (
                  <span
                    key={cap}
                    className="rounded-md border px-2 py-0.5 text-[11px]"
                    style={{ borderColor: "var(--border)", backgroundColor: "var(--bg2)", color: "var(--text)" }}
                  >
                    {cap}
                  </span>
                ))}
              </div>
            </div>

            <div className="mt-4 space-y-1 border-t pt-3 text-[11px]" style={{ borderColor: "var(--border)" }}>
              <div className="flex justify-between gap-2">
                <span style={{ color: "var(--muted)" }}>Developer / Upstream:</span>
                <span className="font-medium" style={{ color: "var(--text)" }}>{m.developer}</span>
              </div>
              <div className="flex justify-between gap-2">
                <span style={{ color: "var(--muted)" }}>Disk Footprint:</span>
                <span className="font-mono" style={{ color: "var(--text)" }}>
                  {m.footprintMb > 0 ? `${m.footprintMb} MB` : "Pluggable"}
                </span>
              </div>
              <div className="flex justify-between gap-2">
                <span style={{ color: "var(--muted)" }}>Languages:</span>
                <span className="text-right" style={{ color: "var(--text)" }}>{m.languages}</span>
              </div>
              <div className="pt-1 font-mono text-[10px]" style={{ color: "var(--muted)" }}>
                License: {m.license}
              </div>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}
