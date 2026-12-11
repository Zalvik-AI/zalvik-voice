"""Built-in OpenAI-compatible Local Speech API, CORS PWA bridge, & Mobile Companion."""
from __future__ import annotations

import json
import logging
import os
import socket
import tempfile
import threading
import time
import zipfile
from collections import defaultdict, deque
from pathlib import Path
from typing import Any, Optional

from fastapi import Depends, FastAPI, File, Form, Header, HTTPException, Request, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse, JSONResponse, Response
from pydantic import BaseModel
import uvicorn

from audio_fx import (
    apply_studio_fx,
    edit_audio_clip,
    export_audio_file,
    remove_background_noise,
    score_reference_quality,
    separate_vocals_and_accompaniment,
)
from document_importer import extract_chapters_from_document
from hinglish_ssml import parse_ssml_to_engine_text, resolve_synthesis_language
from model_adapters import AdapterRegistry
from model_discovery import detect_compute_devices, discover_all, run_diagnostics
from tts_kitten import KITTEN_VOICES

MAX_UPLOAD_BYTES = 100 * 1024 * 1024

logger = logging.getLogger("zalvikvoice.http")


def get_lan_ip() -> str:
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("10.255.255.255", 1))
        ip = s.getsockname()[0]
        s.close()
        return ip
    except Exception:
        return "127.0.0.1"


_COMPANION_HTML = """<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
<title>Zalvik Voice · Local Engine Companion</title>
<style>
  :root {
    --bg: #0B1120; --bg2: #111827; --surface: #162033; --elevated: #1E293B;
    --border: #334155; --text: #F1F5F9; --muted: #94A3B8;
    --accent: #2DD4BF; --accent2: #60A5FA; --accent-fg: #0B1120;
    --success: #22C55E; --warn: #F59E0B; --err: #EF4444;
  }
  @media (prefers-color-scheme: light) {
    :root {
      --bg: #F8FAFC; --bg2: #E2E8F0; --surface: #FFFFFF; --elevated: #F1F5F9;
      --border: #CBD5E1; --text: #0F172A; --muted: #475569;
      --accent: #0F766E; --accent2: #2563EB; --accent-fg: #FFFFFF;
    }
  }
  * { box-sizing: border-box; font-family: -apple-system, BlinkMacSystemFont, "Inter", "SF Pro Text", system-ui, sans-serif; }
  body { margin: 0; background: var(--bg); color: var(--text); padding: 16px; max-width: 720px; margin-inline: auto; min-height: 100vh; }
  .card { background: var(--surface); border: 1px solid var(--border); border-radius: 14px; padding: 18px; margin-bottom: 14px; }
  .header { display: flex; align-items: center; justify-content: space-between; gap: 12px; }
  .brand { display: flex; align-items: center; gap: 12px; }
  h1 { font-size: 19px; margin: 0 0 2px; letter-spacing: -0.02em; }
  p.sub { margin: 0; color: var(--muted); font-size: 13px; }
  .pill { font-size: 11px; font-weight: 600; padding: 4px 10px; border-radius: 999px; border: 1px solid var(--border); background: var(--elevated); color: var(--accent); white-space: nowrap; }
  .tabs { display: grid; grid-template-columns: repeat(3, 1fr); gap: 8px; margin-bottom: 14px; }
  .tab { padding: 10px; border-radius: 10px; border: 1px solid var(--border); background: var(--surface); color: var(--muted); font-weight: 600; font-size: 13px; cursor: pointer; }
  .tab.active { background: var(--elevated); border-color: var(--accent); color: var(--text); }
  label { display: block; font-size: 11px; font-weight: 600; color: var(--muted); margin: 12px 0 6px; text-transform: uppercase; letter-spacing: 0.05em; }
  textarea, select, input { width: 100%; border-radius: 10px; border: 1px solid var(--border); background: var(--bg2); color: var(--text); padding: 10px 12px; font-size: 14px; }
  textarea { min-height: 115px; resize: vertical; line-height: 1.45; }
  .row { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; }
  .cues { display: flex; flex-wrap: wrap; gap: 6px; margin-top: 8px; }
  .cue { width: auto; margin: 0; padding: 5px 10px; font-size: 12px; border-radius: 8px; background: var(--elevated); color: var(--text); border: 1px solid var(--border); cursor: pointer; }
  button.primary { width: 100%; margin-top: 14px; border: 0; border-radius: 10px; padding: 12px; font-size: 14px; font-weight: 600; background: var(--accent); color: var(--accent-fg); cursor: pointer; }
  button:disabled { opacity: 0.55; cursor: not-allowed; }
  audio { width: 100%; margin-top: 12px; }
  .status { font-size: 12px; color: var(--muted); margin-top: 8px; }
  pre { background: var(--bg2); border: 1px solid var(--border); border-radius: 10px; padding: 12px; font-size: 12px; overflow-x: auto; color: var(--text); }
</style>
</head>
<body>
  <div class="card">
    <div class="header">
      <div class="brand">
        <svg width="32" height="32" viewBox="0 0 64 64" fill="none" aria-hidden="true">
          <rect width="64" height="64" rx="14" fill="#162033" stroke="#334155" stroke-width="2"/>
          <path d="M16 20H46L20 44H48" stroke="#2DD4BF" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>
          <path d="M11 32H17L21 25L26 39L31 28L35 32H53" stroke="#60A5FA" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>
        </svg>
        <div>
          <h1>Zalvik Voice</h1>
          <p class="sub">Local &amp; LAN Engine Companion · zero third-party cloud uploads.</p>
        </div>
      </div>
      <span class="pill" id="healthPill">Connected</span>
    </div>
    <div id="tokenBox" style="display:none; margin-top: 10px;">
      <label for="apiToken">LAN Bearer Token</label>
      <input id="apiToken" type="password" placeholder="Enter pairing token from Infrastructure -> Developer API" onchange="loadVoices()" />
    </div>
  </div>

  <div class="tabs">
    <button class="tab active" id="tabSpeak" onclick="switchTab('speak')">Create Speech</button>
    <button class="tab" id="tabTranscribe" onclick="switchTab('transcribe')">Transcribe</button>
    <button class="tab" id="tabHealth" onclick="switchTab('health')">Diagnostics</button>
  </div>

  <div class="card" id="panelSpeak">
    <label for="voice">Voice / Engine</label>
    <select id="voice"></select>
    <div class="row">
      <div>
        <label for="lang">Language</label>
        <select id="lang">
          <option value="en">English</option>
          <option value="hi">Hindi</option>
          <option value="hinglish">Hinglish (Code-Switched)</option>
          <option value="es">Spanish</option>
          <option value="fr">French</option>
          <option value="de">German</option>
          <option value="ja">Japanese</option>
          <option value="zh">Chinese</option>
          <option value="None">Auto-Detect</option>
        </select>
      </div>
      <div>
        <label for="fx">Mastering Preset</label>
        <select id="fx">
          <option value="broadcast_warm">Broadcast Warm</option>
          <option value="studio_clean">Studio Clean</option>
          <option value="podcast_crisp">Podcast Crisp</option>
          <option value="cinematic_deep">Cinematic Deep</option>
          <option value="raw">Raw Unprocessed</option>
        </select>
      </div>
    </div>
    <label for="speed">Playback Speed (<span id="speedVal">1.0</span>x)</label>
    <input id="speed" type="range" min="0.7" max="1.4" step="0.05" value="1.0" oninput="document.getElementById('speedVal').textContent=this.value" />
    <label for="script">Script</label>
    <textarea id="script" placeholder="Type text to synthesize on your local workstation...">[warm, conversational] Hello from Zalvik Voice running completely offline on our local workstation.</textarea>
    <div class="cues">
      <button class="cue" type="button" onclick="addCue('[warm, calm] ')">+ Warm</button>
      <button class="cue" type="button" onclick="addCue('[laugh] ')">+ Laugh</button>
      <button class="cue" type="button" onclick="addCue('[sigh] ')">+ Sigh</button>
      <button class="cue" type="button" onclick="addCue('[whisper] ')">+ Whisper</button>
    </div>
    <button class="primary" id="go" onclick="generate()">Generate Speech</button>
    <audio id="player" controls style="display:none"></audio>
    <div class="status" id="status"></div>
  </div>

  <div class="card" id="panelTranscribe" style="display:none">
    <label for="asrModel">Offline ASR Model</label>
    <select id="asrModel">
      <option value="sherpa-parakeet-v3">Parakeet v3 INT8 (Fastest)</option>
      <option value="sherpa-whisper-tiny">Whisper Tiny (Multilingual)</option>
      <option value="faster-whisper-large-v3">Whisper Large v3 (Studio)</option>
    </select>
    <label for="audioFile">Audio or Video File</label>
    <input id="audioFile" type="file" accept="audio/*,video/*" />
    <button class="primary" id="goAsr" onclick="transcribeFile()">Transcribe Locally</button>
    <label for="asrOut">Transcript</label>
    <textarea id="asrOut" readonly placeholder="Transcript appears here..."></textarea>
    <div class="status" id="asrStatus"></div>
  </div>

  <div class="card" id="panelHealth" style="display:none">
    <p class="sub">Live hardware devices, installed models, and task queue from this workstation.</p>
    <button class="primary" onclick="loadDiagnostics()">Refresh Diagnostics</button>
    <pre id="diagOut">Click Refresh Diagnostics to inspect compute devices and model cache.</pre>
  </div>

<script>
function authHeaders() {
  const tok = (document.getElementById('apiToken').value || '').trim();
  return tok ? { 'Authorization': 'Bearer ' + tok } : {};
}
function addCue(cue) {
  const el = document.getElementById('script');
  el.value = el.value + (el.value.endsWith(' ') || !el.value ? '' : ' ') + cue;
}
function switchTab(t) {
  document.getElementById('panelSpeak').style.display = t === 'speak' ? 'block' : 'none';
  document.getElementById('panelTranscribe').style.display = t === 'transcribe' ? 'block' : 'none';
  document.getElementById('panelHealth').style.display = t === 'health' ? 'block' : 'none';
  document.getElementById('tabSpeak').className = 'tab' + (t === 'speak' ? ' active' : '');
  document.getElementById('tabTranscribe').className = 'tab' + (t === 'transcribe' ? ' active' : '');
  document.getElementById('tabHealth').className = 'tab' + (t === 'health' ? ' active' : '');
}
async function checkHealth() {
  try {
    const res = await fetch('/health');
    const data = await res.json();
    if (data.auth_required) {
      document.getElementById('tokenBox').style.display = 'block';
    }
    document.getElementById('healthPill').textContent = data.platform || 'Connected';
  } catch (e) {}
}
async function loadVoices() {
  try {
    const res = await fetch('/v1/voices', { headers: authHeaders() });
    if (!res.ok) return;
    const data = await res.json();
    const sel = document.getElementById('voice');
    sel.innerHTML = '';
    for (const v of data.voices) {
      const opt = document.createElement('option');
      opt.value = v.id;
      opt.textContent = v.label;
      sel.appendChild(opt);
    }
  } catch (e) {}
}
async function generate() {
  const btn = document.getElementById('go');
  const st = document.getElementById('status');
  const pl = document.getElementById('player');
  btn.disabled = true;
  st.textContent = 'Synthesizing locally...';
  const t0 = performance.now();
  try {
    const res = await fetch('/v1/audio/speech', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', ...authHeaders() },
      body: JSON.stringify({
        model: 'zalvik-voice',
        input: document.getElementById('script').value,
        voice: document.getElementById('voice').value,
        language: document.getElementById('lang').value,
        speed: parseFloat(document.getElementById('speed').value),
        fx_preset: document.getElementById('fx').value,
        response_format: 'wav'
      })
    });
    if (!res.ok) throw new Error(await res.text());
    const blob = await res.blob();
    pl.src = URL.createObjectURL(blob);
    pl.style.display = 'block';
    await pl.play().catch(()=>{});
    st.textContent = `Done in ${((performance.now() - t0)/1000).toFixed(2)}s`;
  } catch (e) {
    st.textContent = 'Error: ' + e.message;
  } finally {
    btn.disabled = false;
  }
}
async function transcribeFile() {
  const inp = document.getElementById('audioFile');
  const st = document.getElementById('asrStatus');
  const out = document.getElementById('asrOut');
  if (!inp.files.length) { st.textContent = 'Select a file first.'; return; }
  const btn = document.getElementById('goAsr');
  btn.disabled = true;
  st.textContent = 'Transcribing locally...';
  try {
    const fd = new FormData();
    fd.append('file', inp.files[0]);
    fd.append('model', document.getElementById('asrModel').value);
    const res = await fetch('/v1/audio/transcriptions', { method: 'POST', headers: authHeaders(), body: fd });
    if (!res.ok) throw new Error(await res.text());
    const data = await res.json();
    out.value = data.text || '';
    st.textContent = 'Transcription complete.';
  } catch (e) {
    st.textContent = 'Error: ' + e.message;
  } finally {
    btn.disabled = false;
  }
}
async function loadDiagnostics() {
  const out = document.getElementById('diagOut');
  out.textContent = 'Querying...';
  try {
    const res = await fetch('/v1/diagnostics', { headers: authHeaders() });
    if (!res.ok) throw new Error(await res.text());
    out.textContent = JSON.stringify(await res.json(), null, 2);
  } catch (e) {
    out.textContent = 'Error: ' + e.message;
  }
}
checkHealth().then(loadVoices);
</script>
</body>
</html>
"""


class SpeechRequest(BaseModel):
    model: str = "omnivoice-mlx"
    input: str
    voice: str = "Jasper"
    language: str = "None"
    speed: float = 1.0
    num_steps: int = 32
    instruct: Optional[str] = None
    fx_preset: Optional[str] = None
    response_format: str = "wav"
    worker_id: Optional[str] = None


class WorkerRegisterRequest(BaseModel):
    name: str
    url: str
    auth_token: str = ""
    priority: int = 1
    concurrency_limit: int = 2
    probe: bool = True


class LocalHttpServer:
    def __init__(self, worker_server, data_dir: Optional[Path] = None):
        self.worker = worker_server
        self.data_dir = data_dir or (Path.home() / "Library" / "Application Support" / "ZalvikVoice")
        self.server: Optional[uvicorn.Server] = None
        self.thread: Optional[threading.Thread] = None
        self.host = "127.0.0.1"
        self.port = 8765
        self.auth_token: str = ""

    @property
    def is_running(self) -> bool:
        return self.thread is not None and self.thread.is_alive()

    def _profiles(self) -> list[dict]:
        p_file = self.data_dir / "profiles.json"
        if not p_file.exists():
            return []
        try:
            return json.loads(p_file.read_text())
        except Exception:
            return []

    def _build_app(self) -> FastAPI:
        app = FastAPI(
            title="Zalvik Voice Local & LAN API",
            version="2.0.0",
            description="OpenAI-compatible speech synthesis, voice cloning, ASR transcription, stem separation, and remote worker orchestration.",
        )
        rate_limit_rpm = max(10, int(os.environ.get("ZALVIK_RATE_LIMIT_RPM", "120")))
        rate_buckets: dict[str, deque[float]] = defaultdict(deque)
        rate_lock = threading.Lock()

        app.add_middleware(
            CORSMiddleware,
            allow_origins=["*"],
            allow_credentials=False,
            allow_methods=["*"],
            allow_headers=["*"],
        )

        @app.middleware("http")
        async def rate_limit_and_headers(request: Request, call_next):
            if request.url.path.startswith("/v1/"):
                ip = request.client.host if request.client else "unknown"
                now = time.monotonic()
                with rate_lock:
                    dq = rate_buckets[ip]
                    while dq and now - dq[0] > 60.0:
                        dq.popleft()
                    if len(dq) >= rate_limit_rpm:
                        return JSONResponse({"detail": "Rate limit exceeded. Try again shortly."}, status_code=429)
                    dq.append(now)
            response = await call_next(request)
            response.headers["X-Content-Type-Options"] = "nosniff"
            return response

        async def read_upload_limited(upload: UploadFile) -> bytes:
            data = await upload.read(MAX_UPLOAD_BYTES + 1)
            if len(data) > MAX_UPLOAD_BYTES:
                raise HTTPException(status_code=413, detail="Upload exceeds 100 MB safety limit.")
            return data

        def require_token(authorization: Optional[str] = Header(default=None)) -> None:
            if not self.auth_token:
                return
            expected = f"Bearer {self.auth_token}"
            if authorization != expected:
                raise HTTPException(status_code=401, detail="Invalid or missing Bearer token.")

        @app.get("/", response_class=HTMLResponse)
        def companion_ui():
            return _COMPANION_HTML

        @app.get("/health")
        def health():
            hw = detect_compute_devices()
            return {
                "status": "ok",
                "engine": "zalvik-voice",
                "platform": hw.get("active_device", "local"),
                "ram_gb": hw.get("system_ram_gb", 0.0),
                "auth_required": bool(self.auth_token),
            }

        @app.get("/v1/models", dependencies=[Depends(require_token)])
        def list_models():
            disc = discover_all()
            items = []
            for m in disc["tts_models"] + disc["asr_models"]:
                if m["ready"]:
                    items.append({"id": m["id"], "object": "model", "owned_by": "zalvik-local", "license": m["license"]})
            return {"object": "list", "data": items}

        @app.get("/v1/adapters", dependencies=[Depends(require_token)])
        def list_adapters():
            return {"adapters": AdapterRegistry().list_catalog()}

        @app.get("/v1/voices", dependencies=[Depends(require_token)])
        def list_voices():
            voices = [{"id": f"kitten:{v}", "label": f"KittenTTS · {v} (Apache-2.0)"} for v in KITTEN_VOICES]
            voices.append({"id": "design:male, middle-aged, low pitch", "label": "OmniVoice Design · Studio Male"})
            voices.append({"id": "design:female, young adult, moderate pitch", "label": "OmniVoice Design · Studio Female"})
            for prof in self._profiles():
                voices.append({"id": f"profile:{prof['id']}", "label": f"Cloned · {prof['name']}"})
            return {"voices": voices}

        @app.get("/v1/diagnostics", dependencies=[Depends(require_token)])
        def diagnostics():
            diag = run_diagnostics()
            diag["status"] = self.worker._status_payload()
            return diag

        @app.get("/v1/devices", dependencies=[Depends(require_token)])
        def compute_devices():
            return {"devices": detect_compute_devices()}

        @app.get("/v1/tasks", dependencies=[Depends(require_token)])
        def list_tasks():
            return {"tasks": self.worker._list_tasks()}

        @app.get("/v1/workers", dependencies=[Depends(require_token)])
        def list_workers():
            return {"workers": self.worker.remote_workers.list_nodes(redact_token=True)}

        @app.post("/v1/workers", dependencies=[Depends(require_token)])
        def register_worker(req: WorkerRegisterRequest):
            node = self.worker.remote_workers.register(
                name=req.name,
                url=req.url,
                auth_token=req.auth_token,
                priority=req.priority,
                concurrency_limit=req.concurrency_limit,
                probe=req.probe,
            )
            return {
                "worker": node,
                "workers": self.worker.remote_workers.list_nodes(redact_token=True),
            }

        @app.post("/v1/workers/probe", dependencies=[Depends(require_token)])
        def probe_workers():
            return {"workers": self.worker.remote_workers.probe_all()}

        @app.delete("/v1/workers/{worker_id}", dependencies=[Depends(require_token)])
        def delete_worker(worker_id: str):
            removed = self.worker.remote_workers.remove(worker_id)
            if not removed:
                raise HTTPException(status_code=404, detail=f"Worker {worker_id} not found.")
            return {"removed": True, "workers": self.worker.remote_workers.list_nodes(redact_token=True)}

        @app.post("/v1/audio/speech", dependencies=[Depends(require_token)])
        def create_speech(req: SpeechRequest):
            if not req.input.strip():
                raise HTTPException(status_code=400, detail="Input text is empty.")
            parsed = parse_ssml_to_engine_text(req.input)
            clean_text = parsed["text"] or req.input
            lang_param = resolve_synthesis_language(req.language, parsed)
            eff_speed = max(0.65, min(1.5, float(req.speed) * float(parsed.get("speed_multiplier", 1.0))))
            with tempfile.TemporaryDirectory() as td:
                wav_path = str(Path(td) / "out.wav")
                if req.worker_id:
                    payload = req.model_dump(exclude={"worker_id"})
                    payload["input"] = clean_text
                    payload["speed"] = eff_speed
                    self.worker.remote_workers.dispatch_speech(
                        worker_id=req.worker_id,
                        payload=payload,
                        out_wav_path=wav_path,
                    )
                else:
                    with self.worker.synth_api_lock:
                        if req.voice.startswith("kitten:") or req.model == "kitten-tts-mini":
                            v_name = req.voice.split(":", 1)[1] if ":" in req.voice else req.voice
                            self.worker.kitten.synthesize(
                                text=clean_text,
                                output_wav_path=wav_path,
                                voice=v_name,
                                speed=eff_speed,
                            )
                        elif req.voice.startswith("profile:"):
                            pid = req.voice.split(":", 1)[1]
                            prof = next((p for p in self._profiles() if p["id"] == pid), None)
                            if not prof:
                                raise HTTPException(status_code=404, detail=f"Voice profile {pid} not found.")
                            self.worker.engine.synthesize(
                                text=clean_text,
                                output_wav_path=wav_path,
                                language=lang_param,
                                prompt_path=prof["promptNpzPath"],
                                ref_text=prof["refText"],
                                num_steps=req.num_steps,
                                speed=eff_speed,
                            )
                        else:
                            inst = req.instruct or (
                                req.voice.split(":", 1)[1] if req.voice.startswith("design:") else "male, middle-aged, low pitch"
                            )
                            self.worker.engine.synthesize(
                                text=clean_text,
                                output_wav_path=wav_path,
                                language=lang_param,
                                instruct=inst,
                                num_steps=req.num_steps,
                                speed=eff_speed,
                            )

                if req.fx_preset and req.fx_preset not in ("raw", "studio_clean"):
                    apply_studio_fx(source_path=wav_path, out_wav_path=wav_path, preset=req.fx_preset)

                fmt = req.response_format.lower()
                if fmt in ("mp3", "aac", "m4a", "flac"):
                    out_comp = str(Path(td) / f"out.{fmt}")
                    export_audio_file(wav_path, out_comp, fmt=fmt)
                    data = Path(out_comp).read_bytes()
                    media = "audio/mpeg" if fmt == "mp3" else ("audio/flac" if fmt == "flac" else "audio/mp4")
                else:
                    data = Path(wav_path).read_bytes()
                    media = "audio/wav"
                return Response(content=data, media_type=media)

        @app.post("/v1/audio/transcriptions", dependencies=[Depends(require_token)])
        async def create_transcription(
            file: UploadFile = File(...),
            model: str = Form("sherpa-parakeet-v3"),
            language: Optional[str] = Form(None),
        ):
            from asr_engine import transcribe_reference

            with tempfile.NamedTemporaryFile(suffix=Path(file.filename or "audio.wav").suffix, delete=True) as tmp:
                tmp.write(await file.read())
                tmp.flush()
                res = transcribe_reference(
                    audio_path=tmp.name,
                    model_id=model,
                    language=language,
                    auto_trim_long=False,
                )
                return JSONResponse({"text": res["text"], "language": res["language"], "segments": res["segments"]})

        @app.post("/v1/audio/denoise", dependencies=[Depends(require_token)])
        async def denoise_audio(
            file: UploadFile = File(...),
            noise_floor_db: float = Form(-26.0),
            highpass_hz: int = Form(85),
        ):
            with tempfile.TemporaryDirectory() as td:
                src = Path(td) / f"in{Path(file.filename or 'in.wav').suffix}"
                src.write_bytes(await file.read())
                out = Path(td) / "clean.wav"
                remove_background_noise(str(src), str(out), noise_floor_db=noise_floor_db, highpass_hz=highpass_hz)
                return Response(content=out.read_bytes(), media_type="audio/wav")

        @app.post("/v1/audio/edit", dependencies=[Depends(require_token)])
        async def edit_audio(
            file: UploadFile = File(...),
            trim_start_s: Optional[float] = Form(None),
            trim_end_s: Optional[float] = Form(None),
            gain_db: float = Form(0.0),
            fade_in_ms: int = Form(0),
            fade_out_ms: int = Form(0),
            speed: float = Form(1.0),
            reverse: bool = Form(False),
        ):
            with tempfile.TemporaryDirectory() as td:
                src = Path(td) / f"in{Path(file.filename or 'in.wav').suffix}"
                src.write_bytes(await file.read())
                out = Path(td) / "edited.wav"
                edit_audio_clip(
                    str(src),
                    str(out),
                    trim_start_s=trim_start_s,
                    trim_end_s=trim_end_s,
                    gain_db=gain_db,
                    fade_in_ms=fade_in_ms,
                    fade_out_ms=fade_out_ms,
                    speed=speed,
                    reverse=reverse,
                )
                return Response(content=out.read_bytes(), media_type="audio/wav")

        @app.post("/v1/audio/stems", dependencies=[Depends(require_token)])
        async def separate_stems_endpoint(file: UploadFile = File(...)):
            with tempfile.TemporaryDirectory() as td:
                src = Path(td) / f"in{Path(file.filename or 'in.wav').suffix}"
                src.write_bytes(await file.read())
                voc = Path(td) / "vocals.wav"
                mus = Path(td) / "accompaniment.wav"
                res = separate_vocals_and_accompaniment(str(src), str(voc), str(mus))
                zpath = Path(td) / "stems.zip"
                with zipfile.ZipFile(zpath, "w", compression=zipfile.ZIP_DEFLATED) as zf:
                    zf.write(voc, arcname="vocals.wav")
                    zf.write(mus, arcname="accompaniment.wav")
                    zf.writestr("report.json", json.dumps(res, indent=2))
                return Response(content=zpath.read_bytes(), media_type="application/zip")

        @app.post("/v1/audio/quality", dependencies=[Depends(require_token)])
        async def score_quality_endpoint(file: UploadFile = File(...)):
            raw = await read_upload_limited(file)
            with tempfile.TemporaryDirectory() as td:
                src = Path(td) / f"in{Path(file.filename or 'in.wav').suffix}"
                src.write_bytes(raw)
                return JSONResponse(score_reference_quality(str(src)))

        @app.post("/v1/documents/extract", dependencies=[Depends(require_token)])
        async def extract_document_endpoint(file: UploadFile = File(...)):
            raw = await read_upload_limited(file)
            with tempfile.TemporaryDirectory() as td:
                src = Path(td) / Path(file.filename or "doc.txt").name
                src.write_bytes(raw)
                chapters = extract_chapters_from_document(str(src))
                return JSONResponse({"chapters": chapters})

        return app

    def start(self, host: str = "127.0.0.1", port: int = 8765, auth_token: Optional[str] = None) -> dict:
        if self.is_running:
            if host == self.host and port == self.port and (auth_token or "") == self.auth_token:
                return self.info()
            self.stop()

        self.host = host
        self.port = int(port)
        self.auth_token = (auth_token or "").strip()
        cfg = uvicorn.Config(self._build_app(), host=self.host, port=self.port, log_level="warning")
        self.server = uvicorn.Server(cfg)
        self.thread = threading.Thread(target=self.server.run, daemon=True)
        self.thread.start()
        return self.info()

    def stop(self) -> dict:
        if self.server is not None:
            self.server.should_exit = True
        if self.thread is not None and self.thread.is_alive():
            self.thread.join(timeout=2.0)
        self.server = None
        self.thread = None
        return self.info()

    def info(self) -> dict:
        lan_ip = get_lan_ip()
        return {
            "running": self.is_running,
            "host": self.host,
            "port": self.port,
            "auth_required": bool(self.auth_token),
            "local_url": f"http://127.0.0.1:{self.port}",
            "lan_url": f"http://{lan_ip}:{self.port}" if self.host == "0.0.0.0" else None,
        }
