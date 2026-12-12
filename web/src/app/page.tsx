import Link from "next/link";
import { ArrowRight, CheckCircle2, Cpu, FileText, Globe, Layers, Lock, ShieldCheck, Terminal } from "lucide-react";
import AudioShowcasePlayer from "@/components/AudioShowcasePlayer";
import ScreenshotGallery from "@/components/ScreenshotGallery";
import TierCalculator from "@/components/TierCalculator";
import { DEMO_CLIPS, M5_BENCHMARKS, PLATFORM_MATRIX, PUBLIC_DOWNLOAD_ENABLED, RELEASE_INFO, WORKSPACES } from "@/data/siteData";

export default function HomePage() {
  const k = M5_BENCHMARKS.benchmarks.kitten_tts_mini;
  const o = M5_BENCHMARKS.benchmarks.omnivoice_mlx_bf16;
  const a = M5_BENCHMARKS.benchmarks.sherpa_parakeet_v3;
  const d = M5_BENCHMARKS.benchmarks.audio_dsp;

  return (
    <div className="mx-auto max-w-6xl space-y-16 px-4 py-10 sm:px-6 sm:py-14">
      {/* 1. Hero Section */}
      <section className="space-y-6">
        <div className="grid items-center gap-8 lg:grid-cols-12">
          <div className="space-y-6 lg:col-span-7">
            <div className="flex flex-wrap items-center gap-2">
              <span
                className="rounded-full border px-3 py-1 font-mono text-xs font-semibold"
                style={{ borderColor: "var(--accent)", backgroundColor: "var(--surface)", color: "var(--accent)" }}
              >
                v{RELEASE_INFO.version} · GNU AGPL-3.0
              </span>
              <span
                className="rounded-full border px-3 py-1 font-mono text-xs"
                style={{ borderColor: "var(--border)", backgroundColor: "var(--surface)", color: "var(--muted)" }}
              >
                Apple M5 16 GB Verified · {o.speed_x_realtime}x Real-Time MLX
              </span>
            </div>

            <h1 className="text-4xl font-extrabold tracking-tight sm:text-5xl lg:text-5xl" style={{ color: "var(--text)" }}>
              Your voice. Your device. <span style={{ color: "var(--accent)" }}>Your creative freedom.</span>
            </h1>

            <p className="max-w-2xl text-base leading-relaxed sm:text-lg" style={{ color: "var(--muted)" }}>
              Zalvik Voice is a local-first AI audio workstation for speech synthesis, Hinglish &amp; multilingual speech,
              authorized voice cloning, multi-speaker audiobooks, offline transcription, stem separation, and video dubbing
              — without cloud uploads, accounts, or paywalls.
            </p>

            <div className="flex flex-wrap gap-3">
              <Link
                href="/downloads"
                className="inline-flex items-center gap-2 rounded-xl px-5 py-3 text-sm font-semibold"
                style={{ backgroundColor: "var(--accent)", color: "var(--accent-fg)" }}
              >
                <FileText className="h-4 w-4" />
                {PUBLIC_DOWNLOAD_ENABLED ? "macOS release & checksum" : "Check macOS release status"}
              </Link>
              <Link
                href="/workstation"
                className="inline-flex items-center gap-2 rounded-xl border px-5 py-3 text-sm font-semibold"
                style={{ borderColor: "var(--border)", backgroundColor: "var(--surface)", color: "var(--text)" }}
              >
                <Globe className="h-4 w-4" style={{ color: "var(--accent2)" }} />
                Open Browser PWA
              </Link>
              <Link
                href="/docs"
                className="inline-flex items-center gap-2 rounded-xl border px-5 py-3 text-sm font-semibold"
                style={{ borderColor: "var(--border)", backgroundColor: "var(--bg2)", color: "var(--muted)" }}
              >
                <Terminal className="h-4 w-4" />
                API, SDKs &amp; Docs
              </Link>
            </div>
          </div>

          <div
            className="overflow-hidden rounded-2xl border p-2 lg:col-span-5"
            style={{ backgroundColor: "#0B111F", borderColor: "var(--border)" }}
          >
            <img
              src="/og-preview.png"
              alt="Zalvik Voice ZV Emblem & Workstation Identity"
              width={1280}
              height={640}
              className="h-auto w-full rounded-xl object-cover"
            />
          </div>
        </div>

        <div className="grid gap-3 pt-2 sm:grid-cols-4">
          {[
            { label: "Cloud Dependency", value: "0 Bytes Uploaded" },
            { label: "OmniVoice 0.6B (MLX)", value: `${o.speed_x_realtime}x Realtime` },
            { label: "KittenTTS Mini 0.8", value: `${k.speed_x_realtime}x Realtime (Apache-2.0)` },
            { label: "Parakeet TDT v3 ASR", value: `${a.speed_x_realtime}x Realtime (INT8)` },
          ].map((stat) => (
            <div
              key={stat.label}
              className="rounded-xl border p-3.5"
              style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
            >
              <div className="text-[11px] font-medium uppercase tracking-wider" style={{ color: "var(--muted)" }}>
                {stat.label}
              </div>
              <div className="mt-1 font-mono text-sm font-bold" style={{ color: "var(--text)" }}>
                {stat.value}
              </div>
            </div>
          ))}
        </div>
      </section>

      {/* 2. Authentic UI Showcase */}
      <section className="space-y-4">
        <ScreenshotGallery />
      </section>

      {/* 3. Authentic Offline Audio Showcase */}
      <section className="space-y-4">
        <AudioShowcasePlayer clips={DEMO_CLIPS} />
      </section>

      {/* 4. Six Unified Workspaces */}
      <section className="space-y-6">
        <div>
          <h2 className="text-2xl font-bold tracking-tight sm:text-3xl" style={{ color: "var(--text)" }}>
            Six Focused Audio Workspaces
          </h2>
          <p className="mt-1 text-sm" style={{ color: "var(--muted)" }}>
            Original ergonomic layout built for sustained vocal creation, post-production, and local automation.
          </p>
        </div>

        <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
          {WORKSPACES.map((ws) => (
            <div
              key={ws.name}
              className="rounded-2xl border p-5"
              style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
            >
              <div className="flex items-center justify-between gap-2">
                <h3 className="text-base font-bold" style={{ color: "var(--text)" }}>
                  {ws.name}
                </h3>
                <Layers className="h-4 w-4" style={{ color: "var(--accent)" }} />
              </div>
              <p className="mt-0.5 text-xs font-medium" style={{ color: "var(--accent2)" }}>
                {ws.subtitle}
              </p>
              <ul className="mt-3 space-y-1.5 text-xs" style={{ color: "var(--muted)" }}>
                {ws.points.map((pt) => (
                  <li key={pt} className="flex items-start gap-2">
                    <CheckCircle2 className="mt-0.5 h-3.5 w-3.5 shrink-0" style={{ color: "var(--accent)" }} />
                    <span>{pt}</span>
                  </li>
                ))}
              </ul>
            </div>
          ))}
        </div>
      </section>

      {/* 5. Privacy & Local Architecture Matrix */}
      <section
        className="rounded-2xl border p-6"
        style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
      >
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="flex items-center gap-2 text-xl font-bold" style={{ color: "var(--text)" }}>
              <Lock className="h-5 w-5" style={{ color: "var(--accent)" }} />
              Local-First Architecture vs Hosted SaaS APIs
            </h2>
            <p className="mt-1 text-xs" style={{ color: "var(--muted)" }}>
              Keep scripts, private voice recordings, and custom pronunciation dictionaries on your own SSD.
            </p>
          </div>
          <Link href="/community" className="text-xs font-semibold hover:underline" style={{ color: "var(--accent)" }}>
            Read Threat Model &rarr;
          </Link>
        </div>

        <div className="mt-5 overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead>
              <tr className="border-b" style={{ borderColor: "var(--border)", color: "var(--muted)" }}>
                <th className="py-2.5 pr-4 font-semibold">Capability</th>
                <th className="py-2.5 pr-4 font-semibold">Zalvik Voice (Local / LAN)</th>
                <th className="py-2.5 font-semibold">Typical Hosted Voice SaaS</th>
              </tr>
            </thead>
            <tbody className="divide-y" style={{ borderColor: "var(--border)" }}>
              {[
                ["Audio & Script Privacy", "100% offline inference on local CPU/GPU", "Uploaded to third-party servers"],
                ["Account & Authentication", "No mandatory login or cloud gate", "Account login & billing wall required"],
                ["Character / Generation Limits", "Bounded only by your local compute", "Metered character credits & SaaS tiers"],
                ["Developer REST API & SDKs", "Built-in OpenAI-compatible localhost/LAN server", "Per-request billed API gateway"],
                ["License Transparency", "GNU AGPL-3.0 app + per-model upstream license labels", "Proprietary black-box service"],
              ].map(([cap, local, cloud]) => (
                <tr key={cap}>
                  <td className="py-2.5 pr-4 font-semibold" style={{ color: "var(--text)" }}>{cap}</td>
                  <td className="py-2.5 pr-4" style={{ color: "var(--accent)" }}>{local}</td>
                  <td className="py-2.5" style={{ color: "var(--muted)" }}>{cloud}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>

      {/* 6. Cross-Platform Verification Matrix */}
      <section className="space-y-4">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <div>
            <h2 className="text-2xl font-bold tracking-tight" style={{ color: "var(--text)" }}>
              Cross-Platform Engineering Matrix
            </h2>
            <p className="text-xs" style={{ color: "var(--muted)" }}>
              Transparent status distinguishing binaries verified directly on hardware from source &amp; CI-ready targets.
            </p>
          </div>
          <Link href="/downloads" className="inline-flex items-center gap-1 text-xs font-semibold hover:underline" style={{ color: "var(--accent)" }}>
            All Platform Guides <ArrowRight className="h-3.5 w-3.5" />
          </Link>
        </div>

        <div className="grid gap-3 md:grid-cols-2">
          {PLATFORM_MATRIX.map((p) => (
            <div
              key={p.platform}
              className="rounded-xl border p-4"
              style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
            >
              <div className="flex items-center justify-between gap-2">
                <h3 className="text-sm font-bold" style={{ color: "var(--text)" }}>
                  {p.platform}
                </h3>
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
              <div className="mt-1 font-mono text-[11px]" style={{ color: "var(--muted)" }}>
                {p.target}
              </div>
              <p className="mt-2 text-xs leading-relaxed" style={{ color: "var(--muted)" }}>
                {p.details}
              </p>
            </div>
          ))}
        </div>
      </section>

      {/* 7. Measured Apple M5 Hardware Benchmarks */}
      <section
        className="rounded-2xl border p-6"
        style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
      >
        <div className="flex flex-wrap items-center justify-between gap-3">
          <div>
            <h2 className="flex items-center gap-2 text-xl font-bold" style={{ color: "var(--text)" }}>
              <Cpu className="h-5 w-5" style={{ color: "var(--accent)" }} />
              Reproducible Benchmarks ({M5_BENCHMARKS.chip_brand} · {M5_BENCHMARKS.hardware.system_ram_gb} GB RAM)
            </h2>
            <p className="mt-1 text-xs" style={{ color: "var(--muted)" }}>
              Measured locally via scripts/benchmark_m5.py — zero estimates or extrapolated numbers.
            </p>
          </div>
          <Link href="/benchmarks" className="text-xs font-semibold hover:underline" style={{ color: "var(--accent)" }}>
            Inspect Full Raw Telemetry &rarr;
          </Link>
        </div>

        <div className="mt-4 grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
          {[
            { name: "OmniVoice 0.6B MLX", metric: `${o.speed_x_realtime}x RT (${o.synthesis_16step_s}s / ${o.audio_duration_s}s)`, sub: `Cold load ${o.cold_load_s}s · Peak ${o.mlx_peak_mb} MB MLX` },
            { name: "KittenTTS Mini 0.8", metric: `${k.speed_x_realtime}x RT (${k.synthesis_s}s / ${k.audio_duration_s}s)`, sub: `Cold load ${k.cold_load_s}s · RSS ${k.rss_after_mb} MB` },
            { name: "Parakeet TDT v3 ASR", metric: `${a.speed_x_realtime}x RT (${a.elapsed_s}s / ${a.audio_duration_s}s)`, sub: "Offline Sherpa-ONNX INT8" },
            { name: "Noise + STFT Stems", metric: `${d.denoise_afftdn_s}s / ${d.stft_stem_separation_s}s`, sub: `On ${d.clip_duration_s}s audio clip` },
          ].map((row) => (
            <div key={row.name} className="rounded-xl border p-3.5" style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}>
              <div className="text-xs font-semibold" style={{ color: "var(--text)" }}>{row.name}</div>
              <div className="mt-1 font-mono text-sm font-bold" style={{ color: "var(--accent)" }}>{row.metric}</div>
              <div className="mt-1 text-[11px]" style={{ color: "var(--muted)" }}>{row.sub}</div>
            </div>
          ))}
        </div>
      </section>

      {/* 8. Local Hardware & Savings Planner */}
      <section>
        <TierCalculator />
      </section>

      {/* 9. Open-Source & Ecosystem Card */}
      <section
        className="rounded-2xl border p-6 sm:p-8"
        style={{ backgroundColor: "var(--elevated)", borderColor: "var(--border)" }}
      >
        <div className="flex flex-wrap items-center justify-between gap-4">
          <div className="max-w-2xl space-y-2">
            <div className="flex items-center gap-2 text-xs font-semibold" style={{ color: "var(--accent)" }}>
              <ShieldCheck className="h-4 w-4" />
              GNU AGPL-3.0 + Transparent Upstream Model Notices
            </div>
            <h2 className="text-2xl font-bold" style={{ color: "var(--text)" }}>
              Built openly for creators, researchers, and sovereign pipelines
            </h2>
            <p className="text-xs leading-relaxed sm:text-sm" style={{ color: "var(--muted)" }}>
              Zalvik Voice respects both copyleft software freedom under GNU AGPL-3.0 and the exact upstream model terms
              of OmniVoice, KittenTTS, Parakeet, Whisper, and NLLB-200. Commercial projects can filter for Apache-2.0 /
              MIT weights directly in the app and model directory.
            </p>
          </div>
          <div className="flex flex-wrap gap-3">
            <Link
              href="/models"
              className="rounded-xl border px-4 py-2.5 text-xs font-semibold"
              style={{ borderColor: "var(--border)", backgroundColor: "var(--surface)", color: "var(--text)" }}
            >
              Browse Models
            </Link>
            <Link
              href="/downloads"
              className="rounded-xl px-4 py-2.5 text-xs font-semibold"
              style={{ backgroundColor: "var(--accent)", color: "var(--accent-fg)" }}
            >
              Get Zalvik Voice
            </Link>
          </div>
        </div>
      </section>
    </div>
  );
}
