# Reproducible Benchmark Methodology

All reported numbers are executed locally via [`scripts/benchmark_m5.py`](../scripts/benchmark_m5.py), saving raw JSON into [`benchmarks/m5_16gb_results.json`](../benchmarks/m5_16gb_results.json) and Markdown tables into [`benchmarks/BENCHMARK_REPORT.md`](../benchmarks/BENCHMARK_REPORT.md).

## Verified Reference Run (`2026-12-07`)

- **Host Machine**: Apple M5 (`arm64`), 10 CPU cores, 16.0 GB Unified RAM, macOS Darwin
- **Active Compute Backend**: `Apple Silicon MLX Metal (arm64)`
- **Peak Process RSS**: `1277.0 MB`

| Workload | Cold Load (s) | Run Time (s) | Output Clip (s) | Speed | Memory Readout |
|---|---:|---:|---:|---:|---|
| KittenTTS Mini 0.8 (ONNX CPU) | 4.032 | 6.246 | 7.98 | 1.28x RT | 541.4 MB RSS |
| OmniVoice 0.6B Cloning (MLX `bf16`, 16 steps) | 12.958 | 3.958 | 7.96 | 2.01x RT | 3747.7 MB MLX / 287.8 MB RSS |
| Parakeet TDT 0.6B v3 INT8 ASR | — | 6.376 | 7.96 | 1.25x RT | Offline INT8 ONNX |
| Noise Removal (`afftdn`) | — | 0.349 | 7.96 | Subprocess | Subprocess FFmpeg |
| STFT Vocal Stem Separation | — | 1.293 | 7.96 | In-process | SciPy STFT |

## Re-Running Benchmarks Locally

```bash
/path/to/.venv/bin/python scripts/benchmark_m5.py
```

*Honesty Note*: Cloud competitor speeds and pricing are not fabricated or copied into comparative tables without identical controlled side-by-side measurements.
