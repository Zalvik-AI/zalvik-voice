#!/usr/bin/env bash
set -euo pipefail

echo "=== Zalvik Voice Linux Audio & Compute Probe ==="
if command -v pw-cli >/dev/null 2>&1 && pw-cli info >/dev/null 2>&1; then
  echo "Audio server: PipeWire (active)"
elif command -v pactl >/dev/null 2>&1 && pactl info >/dev/null 2>&1; then
  echo "Audio server: PulseAudio (active)"
elif command -v aplay >/dev/null 2>&1; then
  echo "Audio fallback: ALSA ($(aplay -l | head -n 4 | tr '\n' ';'))"
else
  echo "Audio server: none detected (install pipewire or pulseaudio-utils)"
fi

if command -v nvidia-smi >/dev/null 2>&1; then
  echo "Compute GPU: NVIDIA CUDA ($(nvidia-smi --query-gpu=name,memory.total --format=csv,noheader | head -n 1))"
elif command -v rocminfo >/dev/null 2>&1; then
  echo "Compute GPU: AMD ROCm detected"
else
  echo "Compute fallback: x86_64/arm64 CPU"
fi
