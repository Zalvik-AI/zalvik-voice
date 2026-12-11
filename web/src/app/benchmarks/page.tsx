import type { Metadata } from "next";
import Link from "next/link";
import { M5_BENCHMARKS } from "@/data/siteData";

export const metadata: Metadata = {
  title: "Apple Silicon M5 Benchmarks",
  description:
    "Reproducible local audio inference benchmarks measured on Apple M5 16 GB RAM running MLX Metal, KittenTTS ONNX, Parakeet TDT v3, and DSP pipelines.",
};

export default function BenchmarksPage() {
  const hw = M5_BENCHMARKS.hardware;
  const b = M5_BENCHMARKS.benchmarks;

  const rows = [
    {
      workload: "KittenTTS Mini 0.8 (ONNX CPU)",
      coldLoad: `${b.kitten_tts_mini.cold_load_s}s`,
      runtime: `${b.kitten_tts_mini.synthesis_s}s`,
      clipLen: `${b.kitten_tts_mini.audio_duration_s}s`,
      speed: `${b.kitten_tts_mini.speed_x_realtime}x RT`,
      memory: `${b.kitten_tts_mini.rss_after_mb} MB RSS`,
    },
    {
      workload: "OmniVoice 0.6B Cloning (MLX bf16, 16 steps)",
      coldLoad: `${b.omnivoice_mlx_bf16.cold_load_s}s`,
      runtime: `${b.omnivoice_mlx_bf16.synthesis_16step_s}s`,
      clipLen: `${b.omnivoice_mlx_bf16.audio_duration_s}s`,
      speed: `${b.omnivoice_mlx_bf16.speed_x_realtime}x RT`,
      memory: `${b.omnivoice_mlx_bf16.mlx_peak_mb} MB MLX / ${b.omnivoice_mlx_bf16.rss_after_mb} MB RSS`,
    },
    {
      workload: "Parakeet TDT 0.6B v3 INT8 ASR",
      coldLoad: "—",
      runtime: `${b.sherpa_parakeet_v3.elapsed_s}s`,
      clipLen: `${b.sherpa_parakeet_v3.audio_duration_s}s`,
      speed: `${b.sherpa_parakeet_v3.speed_x_realtime}x RT`,
      memory: "Offline INT8 ONNX",
    },
    {
      workload: "Noise Removal (FFmpeg afftdn)",
      coldLoad: "—",
      runtime: `${b.audio_dsp.denoise_afftdn_s}s`,
      clipLen: `${b.audio_dsp.clip_duration_s}s`,
      speed: "Subprocess DSP",
      memory: "Subprocess FFmpeg",
    },
    {
      workload: "Vocal & Accompaniment Stem Separation",
      coldLoad: "—",
      runtime: `${b.audio_dsp.stft_stem_separation_s}s`,
      clipLen: `${b.audio_dsp.clip_duration_s}s`,
      speed: "SciPy STFT",
      memory: "In-process DSP",
    },
  ];

  return (
    <div className="mx-auto max-w-6xl space-y-10 px-4 py-10 sm:px-6">
      <div className="space-y-2">
        <h1 className="text-3xl font-extrabold tracking-tight sm:text-4xl" style={{ color: "var(--text)" }}>
          Reproducible Performance Benchmarks
        </h1>
        <p className="max-w-3xl text-sm sm:text-base" style={{ color: "var(--muted)" }}>
          Measured directly on consumer hardware via <code className="font-mono text-xs">scripts/benchmark_m5.py</code>.
          Zero simulated timings, zero synthetic scaling, and zero unverified competitor numbers.
        </p>
      </div>

      <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-4">
        {[
          { k: "Processor", v: `${M5_BENCHMARKS.chip_brand} (${hw.cpu_cores} cores)` },
          { k: "Unified Memory", v: `${hw.system_ram_gb} GB` },
          { k: "Compute Backend", v: hw.active_device },
          { k: "Process Peak RSS", v: `${b.omnivoice_mlx_bf16.peak_rss_mb} MB` },
        ].map((item) => (
          <div
            key={item.k}
            className="rounded-xl border p-4"
            style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
          >
            <div className="text-[11px] uppercase tracking-wider" style={{ color: "var(--muted)" }}>
              {item.k}
            </div>
            <div className="mt-1 font-mono text-sm font-bold" style={{ color: "var(--accent)" }}>
              {item.v}
            </div>
          </div>
        ))}
      </div>

      <div
        className="overflow-x-auto rounded-2xl border p-5"
        style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
      >
        <table className="w-full text-left text-xs sm:text-sm">
          <thead>
            <tr className="border-b" style={{ borderColor: "var(--border)", color: "var(--muted)" }}>
              <th className="py-2.5 pr-4 font-semibold">Workload</th>
              <th className="py-2.5 pr-4 font-semibold">Cold Load</th>
              <th className="py-2.5 pr-4 font-semibold">Run Time</th>
              <th className="py-2.5 pr-4 font-semibold">Audio Clip</th>
              <th className="py-2.5 pr-4 font-semibold">Throughput</th>
              <th className="py-2.5 font-semibold">Memory</th>
            </tr>
          </thead>
          <tbody className="divide-y" style={{ borderColor: "var(--border)" }}>
            {rows.map((r) => (
              <tr key={r.workload}>
                <td className="py-3 pr-4 font-semibold" style={{ color: "var(--text)" }}>{r.workload}</td>
                <td className="py-3 pr-4 font-mono" style={{ color: "var(--muted)" }}>{r.coldLoad}</td>
                <td className="py-3 pr-4 font-mono" style={{ color: "var(--text)" }}>{r.runtime}</td>
                <td className="py-3 pr-4 font-mono" style={{ color: "var(--muted)" }}>{r.clipLen}</td>
                <td className="py-3 pr-4 font-mono font-semibold" style={{ color: "var(--accent)" }}>{r.speed}</td>
                <td className="py-3 font-mono text-xs" style={{ color: "var(--muted)" }}>{r.memory}</td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>

      <div
        className="rounded-2xl border p-5 space-y-3"
        style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
      >
        <div className="flex flex-wrap items-center justify-between gap-2">
          <h2 className="text-base font-bold" style={{ color: "var(--text)" }}>
            Methodology &amp; Raw Machine-Readable Output
          </h2>
          <Link href="/benchmarks/m5_16gb_results.json" className="font-mono text-xs hover:underline" style={{ color: "var(--accent)" }}>
            Download m5_16gb_results.json &rarr;
          </Link>
        </div>
        <p className="text-xs leading-relaxed" style={{ color: "var(--muted)" }}>
          OmniVoice encode latency on the synthesized KittenTTS 7.98s reference clip measured{" "}
          <span className="font-mono">{b.omnivoice_mlx_bf16.clone_encode_s}s</span>. Parakeet TDT v3 transcribed the
          resulting cloned clip offline in <span className="font-mono">{b.sherpa_parakeet_v3.elapsed_s}s</span>. Third-party
          SaaS engines are omitted from comparison charts until benchmarked directly under identical text prompts and network conditions.
        </p>
        <pre
          className="max-h-72 overflow-auto rounded-xl border p-4 font-mono text-[11px]"
          style={{ backgroundColor: "var(--bg)", borderColor: "var(--border)", color: "var(--accent2)" }}
        >
          {JSON.stringify(M5_BENCHMARKS, null, 2)}
        </pre>
      </div>
    </div>
  );
}
