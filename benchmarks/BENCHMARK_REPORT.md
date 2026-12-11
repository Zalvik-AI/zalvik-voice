# Zalvik Voice Reproducible Apple Silicon Benchmark Report

- **Chip**: Apple M5 (16.0 GB RAM)
- **Active Compute**: Apple Silicon MLX Metal (arm64)
- **Process Peak RSS**: 1277.0 MB

| Workload | Cold Load (s) | Run Time (s) | Clip Length (s) | Speed | Peak / MLX Mem |
|---|---:|---:|---:|---:|---|
| KittenTTS Mini 0.8 (ONNX CPU) | 4.032 | 6.246 | 7.98 | 1.28x RT | 541.4 MB RSS |
| OmniVoice 0.6B Cloning (MLX bf16, 16 steps) | 12.958 | 3.958 | 7.96 | 2.01x RT | 3747.7 MB MLX / 287.8 MB RSS |
| Parakeet TDT v3 INT8 ASR | — | 6.376 | 7.96 | 1.25x RT | Offline INT8 |
| Noise Removal (`afftdn`) | — | 0.349 | 7.96 | — | Subprocess FFmpeg |
| STFT Stem Separation | — | 1.293 | 7.96 | — | SciPy STFT |
