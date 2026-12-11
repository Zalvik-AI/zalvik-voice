"use client";

import { useEffect, useState } from "react";
import { Activity, Download, FileAudio, Mic, Monitor, Moon, Radio, Server, Sun, Upload, Wand2 } from "lucide-react";

type ThemeChoice = "system" | "dark" | "light";
type ActivePane = "home" | "create" | "media" | "infra";

interface VoiceOption {
  id: string;
  label: string;
}

export default function WebWorkstationClient() {
  const [theme, setTheme] = useState<ThemeChoice>("system");
  const [pane, setPane] = useState<ActivePane>("create");
  const [serverUrl, setServerUrl] = useState("http://127.0.0.1:8765");
  const [token, setToken] = useState("");
  const [connected, setConnected] = useState(false);
  const [serverInfo, setServerInfo] = useState<{ platform?: string; ram_gb?: number } | null>(null);
  const [voices, setVoices] = useState<VoiceOption[]>([
    { id: "kitten:Jasper", label: "KittenTTS · Jasper (Apache-2.0)" },
    { id: "kitten:Bella", label: "KittenTTS · Bella (Apache-2.0)" },
    { id: "design:male, middle-aged, low pitch", label: "OmniVoice Design · Studio Male" },
  ]);
  const [selectedVoice, setSelectedVoice] = useState("kitten:Jasper");
  const [language, setLanguage] = useState("en");
  const [fxPreset, setFxPreset] = useState("broadcast_warm");
  const [speed, setSpeed] = useState(1.0);
  const [script, setScript] = useState(
    "[warm, calm] Welcome to the Zalvik Voice Browser Workstation. All synthesis and audio mastering execute locally on your workstation or LAN server."
  );
  const [audioUrl, setAudioUrl] = useState<string | null>(null);
  const [busyMsg, setBusyMsg] = useState("");
  const [errMsg, setErrMsg] = useState("");
  const [transcript, setTranscript] = useState("");
  const [diagJson, setDiagJson] = useState<string>("");
  const [mediaFile, setMediaFile] = useState<File | null>(null);
  const [processedAudioUrl, setProcessedAudioUrl] = useState<string | null>(null);

  useEffect(() => {
    if (typeof window === "undefined") return;
    if ("serviceWorker" in navigator) {
      navigator.serviceWorker.register("/sw.js").catch(() => {});
    }
    const savedTheme = (localStorage.getItem("zalvik_theme") as ThemeChoice | null) || "system";
    setTheme(savedTheme);
    applyTheme(savedTheme);

    const savedUrl = localStorage.getItem("zalvik_server_url");
    const savedTok = localStorage.getItem("zalvik_server_token");
    if (savedUrl) setServerUrl(savedUrl);
    if (savedTok) setToken(savedTok);
  }, []);

  function applyTheme(next: ThemeChoice) {
    setTheme(next);
    if (typeof document !== "undefined") {
      if (next === "system") {
        document.documentElement.removeAttribute("data-theme");
      } else {
        document.documentElement.setAttribute("data-theme", next);
      }
      localStorage.setItem("zalvik_theme", next);
    }
  }

  function authHeaders(): Record<string, string> {
    const clean = token.trim();
    return clean ? { Authorization: `Bearer ${clean}` } : {};
  }

  async function probeServer(overrideUrl?: string) {
    const base = (overrideUrl ?? serverUrl).trim().replace(/\/+$/, "");
    localStorage.setItem("zalvik_server_url", base);
    localStorage.setItem("zalvik_server_token", token.trim());
    setErrMsg("");
    setBusyMsg("Probing local/LAN server...");
    try {
      const hRes = await fetch(`${base}/health`);
      if (!hRes.ok) throw new Error(`Health returned ${hRes.status}`);
      const hData = await hRes.json();
      setServerInfo(hData);
      setConnected(true);

      const vRes = await fetch(`${base}/v1/voices`, { headers: authHeaders() });
      if (vRes.ok) {
        const vData = await vRes.json();
        if (Array.isArray(vData.voices) && vData.voices.length > 0) {
          setVoices(vData.voices);
          setSelectedVoice(vData.voices[0].id);
        }
      }
      const dRes = await fetch(`${base}/v1/diagnostics`, { headers: authHeaders() });
      if (dRes.ok) {
        setDiagJson(JSON.stringify(await dRes.json(), null, 2));
      }
      setBusyMsg(`Connected · ${hData.platform || "Local Engine"}`);
    } catch (err) {
      setConnected(false);
      setBusyMsg("");
      setErrMsg(err instanceof Error ? err.message : "Could not reach local server. Start Infrastructure -> Local API on macOS, Linux, Windows, or Docker.");
    }
  }

  async function handleSynthesize() {
    const base = serverUrl.trim().replace(/\/+$/, "");
    setErrMsg("");
    setBusyMsg("Synthesizing speech on workstation...");
    try {
      const res = await fetch(`${base}/v1/audio/speech`, {
        method: "POST",
        headers: { "Content-Type": "application/json", ...authHeaders() },
        body: JSON.stringify({
          model: "zalvik-voice",
          input: script,
          voice: selectedVoice,
          language,
          speed,
          fx_preset: fxPreset,
          response_format: "wav",
        }),
      });
      if (!res.ok) throw new Error(await res.text());
      const blob = await res.blob();
      setAudioUrl(URL.createObjectURL(blob));
      setBusyMsg("Speech generated cleanly.");
    } catch (err) {
      setBusyMsg("");
      setErrMsg(err instanceof Error ? err.message : "Synthesis failed");
    }
  }

  function previewBrowserFallbackSpeech() {
    if (typeof window === "undefined" || !("speechSynthesis" in window)) {
      setErrMsg("Web Speech API unavailable in this browser.");
      return;
    }
    window.speechSynthesis.cancel();
    const utt = new SpeechSynthesisUtterance(script.replace(/\[[^\]]+\]/g, ""));
    utt.rate = speed;
    window.speechSynthesis.speak(utt);
    setBusyMsg("Previewing via browser SpeechSynthesis fallback (connect workstation for neural MLX/ONNX voices).");
  }

  async function handleTranscribe() {
    if (!mediaFile) return;
    const base = serverUrl.trim().replace(/\/+$/, "");
    setErrMsg("");
    setBusyMsg("Transcribing locally...");
    try {
      const fd = new FormData();
      fd.append("file", mediaFile);
      fd.append("model", "sherpa-parakeet-v3");
      const res = await fetch(`${base}/v1/audio/transcriptions`, { method: "POST", headers: authHeaders(), body: fd });
      if (!res.ok) throw new Error(await res.text());
      const data = await res.json();
      setTranscript(data.text || "");
      setBusyMsg("Transcription finished.");
    } catch (err) {
      setBusyMsg("");
      setErrMsg(err instanceof Error ? err.message : "Transcription failed");
    }
  }

  async function handleDenoise() {
    if (!mediaFile) return;
    const base = serverUrl.trim().replace(/\/+$/, "");
    setErrMsg("");
    setBusyMsg("Running FFT spectral noise removal...");
    try {
      const fd = new FormData();
      fd.append("file", mediaFile);
      const res = await fetch(`${base}/v1/audio/denoise`, { method: "POST", headers: authHeaders(), body: fd });
      if (!res.ok) throw new Error(await res.text());
      const blob = await res.blob();
      setProcessedAudioUrl(URL.createObjectURL(blob));
      setBusyMsg("Background noise removed.");
    } catch (err) {
      setBusyMsg("");
      setErrMsg(err instanceof Error ? err.message : "Denoise failed");
    }
  }

  return (
    <div
      className="rounded-2xl border p-4 sm:p-6"
      style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
    >
      {/* Top Workstation Strip */}
      <div className="flex flex-wrap items-center justify-between gap-3 border-b pb-4" style={{ borderColor: "var(--border)" }}>
        <div className="flex flex-wrap items-center gap-2">
          {(
            [
              ["create", "Create Speech", Mic],
              ["media", "Audio & Video", Wand2],
              ["infra", "Infrastructure", Server],
            ] as const
          ).map(([id, label, Icon]) => {
            const active = pane === id;
            return (
              <button
                key={id}
                type="button"
                onClick={() => setPane(id)}
                className="flex items-center gap-2 rounded-lg border px-3 py-2 text-xs font-semibold transition sm:text-sm"
                style={{
                  backgroundColor: active ? "var(--elevated)" : "transparent",
                  borderColor: active ? "var(--accent)" : "var(--border)",
                  color: active ? "var(--accent)" : "var(--muted)",
                }}
              >
                <Icon className="h-4 w-4" />
                {label}
              </button>
            );
          })}
        </div>

        {/* Theme Switcher */}
        <div className="flex items-center gap-1 rounded-lg border p-1" style={{ borderColor: "var(--border)", backgroundColor: "var(--bg2)" }}>
          {(
            [
              ["system", "Auto", Monitor],
              ["dark", "Dark", Moon],
              ["light", "Light", Sun],
            ] as const
          ).map(([id, label, Icon]) => {
            const active = theme === id;
            return (
              <button
                key={id}
                type="button"
                onClick={() => applyTheme(id)}
                className="flex items-center gap-1.5 rounded-md px-2.5 py-1 text-xs font-medium"
                style={{
                  backgroundColor: active ? "var(--surface)" : "transparent",
                  color: active ? "var(--text)" : "var(--muted)",
                }}
              >
                <Icon className="h-3.5 w-3.5" />
                {label}
              </button>
            );
          })}
        </div>
      </div>

      {/* Workstation Connection Bar */}
      <div className="mt-4 grid gap-3 rounded-xl border p-3 sm:grid-cols-12" style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}>
        <div className="sm:col-span-5">
          <label className="mb-1 block text-[11px] font-semibold uppercase tracking-wider" style={{ color: "var(--muted)" }}>
            Workstation / Docker API URL
          </label>
          <input
            value={serverUrl}
            onChange={(e) => setServerUrl(e.target.value)}
            placeholder="http://127.0.0.1:8765"
            className="w-full rounded-lg border px-3 py-2 font-mono text-xs"
            style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)", color: "var(--text)" }}
          />
        </div>
        <div className="sm:col-span-4">
          <label className="mb-1 block text-[11px] font-semibold uppercase tracking-wider" style={{ color: "var(--muted)" }}>
            Optional Bearer Token
          </label>
          <input
            type="password"
            value={token}
            onChange={(e) => setToken(e.target.value)}
            placeholder="Token if LAN auth enabled"
            className="w-full rounded-lg border px-3 py-2 font-mono text-xs"
            style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)", color: "var(--text)" }}
          />
        </div>
        <div className="flex items-end gap-2 sm:col-span-3">
          <button
            type="button"
            onClick={() => probeServer()}
            className="flex w-full items-center justify-center gap-2 rounded-lg px-3 py-2 text-xs font-semibold"
            style={{ backgroundColor: "var(--accent)", color: "var(--accent-fg)" }}
          >
            <Radio className="h-3.5 w-3.5" />
            {connected ? "Connected" : "Connect Engine"}
          </button>
        </div>
      </div>

      {pane === "create" && (
        <div className="mt-5 grid gap-4 lg:grid-cols-3">
          <div className="space-y-3 lg:col-span-2">
            <label className="block text-xs font-semibold uppercase tracking-wider" style={{ color: "var(--muted)" }}>
              Script Editor
            </label>
            <textarea
              rows={5}
              value={script}
              onChange={(e) => setScript(e.target.value)}
              className="w-full rounded-xl border p-3 text-sm leading-relaxed"
              style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)", color: "var(--text)" }}
            />
            <div className="flex flex-wrap items-center gap-2">
              <button
                type="button"
                onClick={handleSynthesize}
                disabled={!connected}
                className="rounded-lg px-4 py-2 text-sm font-semibold disabled:opacity-45"
                style={{ backgroundColor: "var(--accent)", color: "var(--accent-fg)" }}
              >
                Generate via Workstation
              </button>
              <button
                type="button"
                onClick={previewBrowserFallbackSpeech}
                className="rounded-lg border px-4 py-2 text-sm font-medium"
                style={{ borderColor: "var(--border)", backgroundColor: "var(--elevated)", color: "var(--text)" }}
              >
                Preview Browser Speech Fallback
              </button>
            </div>
            {audioUrl && (
              <div className="flex flex-wrap items-center gap-3 rounded-xl border p-3" style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}>
                <audio controls src={audioUrl} className="w-full flex-1" />
                <a
                  href={audioUrl}
                  download="zalvik-speech.wav"
                  className="inline-flex items-center gap-1.5 rounded-lg border px-3 py-2 text-xs font-semibold"
                  style={{ borderColor: "var(--border)", backgroundColor: "var(--surface)", color: "var(--accent)" }}
                >
                  <Download className="h-3.5 w-3.5" /> Download WAV
                </a>
              </div>
            )}
          </div>

          <div className="space-y-3 rounded-xl border p-4" style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}>
            <div>
              <label className="mb-1 block text-xs font-semibold" style={{ color: "var(--muted)" }}>
                Voice / Model
              </label>
              <select
                value={selectedVoice}
                onChange={(e) => setSelectedVoice(e.target.value)}
                className="w-full rounded-lg border px-3 py-2 text-xs"
                style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)", color: "var(--text)" }}
              >
                {voices.map((v) => (
                  <option key={v.id} value={v.id}>
                    {v.label}
                  </option>
                ))}
              </select>
            </div>

            <div className="grid grid-cols-2 gap-2">
              <div>
                <label className="mb-1 block text-xs font-semibold" style={{ color: "var(--muted)" }}>
                  Language
                </label>
                <select
                  value={language}
                  onChange={(e) => setLanguage(e.target.value)}
                  className="w-full rounded-lg border px-2 py-2 text-xs"
                  style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)", color: "var(--text)" }}
                >
                  <option value="en">English</option>
                  <option value="hi">Hindi</option>
                  <option value="hinglish">Hinglish (Code-Switched)</option>
                  <option value="es">Spanish</option>
                  <option value="fr">French</option>
                  <option value="de">German</option>
                  <option value="ja">Japanese</option>
                  <option value="None">Auto-Detect</option>
                </select>
              </div>
              <div>
                <label className="mb-1 block text-xs font-semibold" style={{ color: "var(--muted)" }}>
                  Mastering FX
                </label>
                <select
                  value={fxPreset}
                  onChange={(e) => setFxPreset(e.target.value)}
                  className="w-full rounded-lg border px-2 py-2 text-xs"
                  style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)", color: "var(--text)" }}
                >
                  <option value="broadcast_warm">Broadcast Warm</option>
                  <option value="studio_clean">Studio Clean</option>
                  <option value="podcast_crisp">Podcast Crisp</option>
                  <option value="raw">Raw</option>
                </select>
              </div>
            </div>

            <div>
              <label className="mb-1 flex justify-between text-xs font-semibold" style={{ color: "var(--muted)" }}>
                <span>Speed</span>
                <span>{speed.toFixed(2)}x</span>
              </label>
              <input
                type="range"
                min={0.7}
                max={1.4}
                step={0.05}
                value={speed}
                onChange={(e) => setSpeed(parseFloat(e.target.value))}
                className="w-full accent-[var(--accent)]"
              />
            </div>
          </div>
        </div>
      )}

      {pane === "media" && (
        <div className="mt-5 space-y-4">
          <div className="flex flex-wrap items-center gap-3 rounded-xl border p-4" style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}>
            <Upload className="h-5 w-5" style={{ color: "var(--accent)" }} />
            <input
              type="file"
              accept="audio/*,video/*"
              onChange={(e) => setMediaFile(e.target.files?.[0] || null)}
              className="text-xs"
            />
            <div className="ml-auto flex gap-2">
              <button
                type="button"
                disabled={!connected || !mediaFile}
                onClick={handleTranscribe}
                className="rounded-lg px-3 py-2 text-xs font-semibold disabled:opacity-45"
                style={{ backgroundColor: "var(--accent)", color: "var(--accent-fg)" }}
              >
                Transcribe Speech
              </button>
              <button
                type="button"
                disabled={!connected || !mediaFile}
                onClick={handleDenoise}
                className="rounded-lg border px-3 py-2 text-xs font-semibold disabled:opacity-45"
                style={{ borderColor: "var(--border)", backgroundColor: "var(--surface)", color: "var(--text)" }}
              >
                Remove Background Noise
              </button>
            </div>
          </div>

          {processedAudioUrl && (
            <div className="flex items-center gap-3 rounded-xl border p-3" style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}>
              <FileAudio className="h-5 w-5" style={{ color: "var(--accent)" }} />
              <audio controls src={processedAudioUrl} className="w-full flex-1" />
              <a
                href={processedAudioUrl}
                download="denoised.wav"
                className="rounded-lg border px-3 py-2 text-xs font-semibold"
                style={{ borderColor: "var(--border)", color: "var(--accent)" }}
              >
                Download Clean WAV
              </a>
            </div>
          )}

          {transcript && (
            <textarea
              readOnly
              rows={4}
              value={transcript}
              className="w-full rounded-xl border p-3 text-sm"
              style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)", color: "var(--text)" }}
            />
          )}
        </div>
      )}

      {pane === "infra" && (
        <div className="mt-5 space-y-3">
          <div className="flex items-center justify-between">
            <span className="flex items-center gap-2 text-sm font-semibold">
              <Activity className="h-4 w-4" style={{ color: "var(--accent)" }} />
              Workstation Diagnostics &amp; Compute Devices
            </span>
            {serverInfo?.platform && (
              <span className="text-xs font-mono" style={{ color: "var(--accent)" }}>
                {serverInfo.platform} · {serverInfo.ram_gb ?? 0} GB RAM
              </span>
            )}
          </div>
          <pre
            className="max-h-72 overflow-auto rounded-xl border p-3 font-mono text-xs"
            style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)", color: "var(--text)" }}
          >
            {diagJson || "Click Connect Engine above to inspect live hardware, installed models, FFmpeg path, and packages."}
          </pre>
        </div>
      )}

      {(busyMsg || errMsg) && (
        <div className="mt-4 text-xs font-medium" style={{ color: errMsg ? "var(--err)" : "var(--accent)" }}>
          {errMsg || busyMsg}
        </div>
      )}
    </div>
  );
}
