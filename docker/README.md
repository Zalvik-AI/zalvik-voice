# Zalvik Voice Docker Deployment (AGPL-3.0)

> Note: Docker Engine is not installed on the verification macOS host; these container definitions and compose manifests are static-checked and run in GitHub Actions Linux CI (`ci-docker.yml`).

## Quick Start (CPU)

```bash
docker compose -f docker/docker-compose.yml up --build -d
```

- Web & REST API Companion: `http://localhost:8765`
- Dedicated Remote GPU/CPU Worker: `http://localhost:8770` (Bearer token via `ZALVIK_WORKER_TOKEN`)

## NVIDIA CUDA Worker

```bash
docker build -f docker/Dockerfile.cuda -t zalvik-voice-worker:cuda .
docker run --gpus all -p 8770:8770 -v zalvik_models:/data/hf zalvik-voice-worker:cuda
```

## AMD ROCm Worker

```bash
docker build -f docker/Dockerfile.rocm -t zalvik-voice-worker:rocm .
docker run --device=/dev/kfd --device=/dev/dri -p 8770:8770 -v zalvik_models:/data/hf zalvik-voice-worker:rocm
```
