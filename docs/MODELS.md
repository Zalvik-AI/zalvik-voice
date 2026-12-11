# Model Catalog & Licensing Matrix

Application orchestration code is licensed under **GNU AGPL-3.0**. Machine learning weights retain their upstream licenses below (`backend/model_discovery.py` and `backend/model_adapters.py`):

| Model ID | Repository | Engine / Precision | Approx Disk | Commercial Use | Upstream License |
|---|---|---|---:|---|---|
| `omnivoice-mlx` | `k2-fsa/OmniVoice` | MLX Metal (`bfloat16`/`float16`) | 3,116 MB | No (CC-BY-NC weights) | Apache-2.0 / MIT code; CC-BY-NC weights + Boson Higgs Audio 2 Community License tokenizer |
| `kitten-tts-mini` | `KittenML/kitten-tts-mini-0.8` | ONNX Runtime CPU | 78 MB | Yes | Apache-2.0 |
| `sherpa-parakeet-v3` | `csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8` | Sherpa-ONNX INT8 | 640 MB | Yes | CC-BY-4.0 / Apache-2.0 |
| `sherpa-whisper-tiny` | `csukuangfj/sherpa-onnx-whisper-tiny` | Sherpa-ONNX INT8 | 245 MB | Yes | MIT / Apache-2.0 |
| `faster-whisper-large-v3` | `Systran/faster-whisper-large-v3` | CTranslate2 | 3,090 MB | Yes | MIT |
| `nllb-200-distilled-600m` | `facebook/nllb-200-distilled-600M` | Transformers (Offline subprocess) | ~2,400 MB | No | CC-BY-NC-4.0 |
| `zalvik-future-slot` | — | Pluggable `SpeechSynthesisAdapter` | — | Reserved | Reserved future open-weight slot |
