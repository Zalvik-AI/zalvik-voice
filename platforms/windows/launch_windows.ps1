# Windows PowerShell Runtime Provisioning & GPU Detection (CUDA / DirectML / CPU)
param(
    [switch]$WorkerOnly,
    [int]$Port = 8765
)

$ErrorActionPreference = "Stop"
$RootDir = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$VenvDir = Join-Path $env:LOCALAPPDATA "ZalvikVoice\venv"

Write-Host "==> Detecting Windows compute hardware..."
$HasCuda = $false
try {
    $null = & nvidia-smi 2>$null
    if ($LASTEXITCODE -eq 0) { $HasCuda = $true }
} catch {}

if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
    Write-Host "Installing uv package manager..."
    irm https://astral.sh/uv/install.ps1 | iex
}

if (-not (Test-Path (Join-Path $VenvDir "Scripts\python.exe"))) {
    uv venv $VenvDir --python 3.11
}

$Py = Join-Path $VenvDir "Scripts\python.exe"
if ($HasCuda) {
    Write-Host "NVIDIA GPU detected — provisioning CUDA runtime..."
    uv pip install --python $Py torch torchaudio --index-url https://download.pytorch.org/whl/cu124
} else {
    Write-Host "No NVIDIA CUDA GPU found — provisioning CPU / ONNX DirectML runtime..."
    uv pip install --python $Py torch torchaudio onnxruntime-directml
}

uv pip install --python $Py -r (Join-Path $RootDir "backend\requirements.txt") pystray pillow

if ($WorkerOnly) {
    & $Py (Join-Path $RootDir "backend\worker_node.py") --host 0.0.0.0 --port $Port
} else {
    & $Py (Join-Path $RootDir "scripts\desktop_companion.py") --host 127.0.0.1 --port $Port
}
