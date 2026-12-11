# Third-Party Notices & Open-Weight Model Licenses

Zalvik Voice original application code, desktop UI, mobile clients, Python worker/API server, CLI, SDKs, and documentation are copyright the Zalvik Voice contributors and licensed under **GNU Affero General Public License v3.0 (AGPL-3.0)** ([LICENSE](./LICENSE)).

Zalvik Voice integrates and invokes upstream libraries and machine learning models whose licenses remain governed strictly by their respective authors. Users and redistributors must comply with each upstream component's terms:

---

## 1. Speech Synthesis & Tokenizers

- **KittenTTS (`KittenML/kitten-tts-mini-0.8`)** — Code and weights licensed under **Apache License 2.0**. Commercial and private local use permitted under Apache-2.0 conditions.
- **OmniVoice (`k2-fsa/OmniVoice` & `mlx-audio`)** — Framework and integration code licensed under **Apache License 2.0 / MIT**. **Pre-trained model weights** carry **CC-BY-NC** (non-commercial) restrictions upstream.
- **Boson Higgs Audio v2 Tokenizer** — Referenced acoustic tokenizer weights subject to the **Boson Higgs Audio 2 Community License** (`facebook/hf` community conditions; review upstream card before any redistribution).

## 2. Speech Recognition & Translation

- **NVIDIA Parakeet TDT 0.6B v3 INT8 (`csukuangfj/sherpa-onnx-nemo-parakeet-tdt-0.6b-v3-int8`)** — Code and exported model licensed under **CC-BY-4.0 / Apache-2.0**.
- **Sherpa-ONNX (`k2-fsa/sherpa-onnx`)** — Licensed under **Apache License 2.0**.
- **Whisper / Faster-Whisper Large-v3 (`Systran/faster-whisper-large-v3`, CTranslate2)** — Licensed under **MIT License**.
- **Meta NLLB-200 Distilled 600M (`facebook/nllb-200-distilled-600M`)** — Model weights licensed under **CC-BY-NC-4.0** (non-commercial research / personal use upstream).

## 3. Core Runtime Frameworks & Media Tools

- **Python / FastAPI / Uvicorn / Pydantic / SciPy / NumPy / Pillow / SoundFile** — Permissive BSD / MIT / PSF / Apache-2.0 open-source licenses (snapshot enumerated in [SBOM.json](./SBOM.json)).
- **FFmpeg** — Invoked as a local media processing tool under LGPL / GPL terms depending on the user's host build (`brew install ffmpeg` or OS package).
- **Next.js, React, Tailwind CSS, Lucide React** — Web frontend dependencies under MIT / ISC licenses (see `web/package.json`).

---

All trademarks, service marks, and upstream project names belong to their respective owners.
