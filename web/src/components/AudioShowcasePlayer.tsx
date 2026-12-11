"use client";

import { useEffect, useRef, useState } from "react";
import { Pause, Play, ShieldCheck, Volume2 } from "lucide-react";

export interface DemoClip {
  id: string;
  title: string;
  category: string;
  model: string;
  runtime: string;
  license: string;
  audio_url: string;
  duration_s: number;
  synthesis_s: number;
  script: string;
  resolved_script?: string;
  disclosure: string;
}

const CATEGORIES = ["All", "English", "Hindi", "Hinglish", "Expressive"];

function fmtTime(sec: number): string {
  if (!Number.isFinite(sec) || sec < 0) return "0:00";
  const m = Math.floor(sec / 60);
  const s = Math.floor(sec % 60);
  return `${m}:${s.toString().padStart(2, "0")}`;
}

export default function AudioShowcasePlayer({ clips }: { clips: DemoClip[] }) {
  const [category, setCategory] = useState("All");
  const [activeId, setActiveId] = useState<string>(clips[0]?.id ?? "");
  const [isPlaying, setIsPlaying] = useState(false);
  const [currentTime, setCurrentTime] = useState(0);
  const [duration, setDuration] = useState(clips[0]?.duration_s ?? 0);
  const [volume, setVolume] = useState(0.9);
  const audioRef = useRef<HTMLAudioElement | null>(null);

  const visible = category === "All" ? clips : clips.filter((c) => c.category === category);
  const activeClip = clips.find((c) => c.id === activeId) ?? clips[0];

  useEffect(() => {
    const el = audioRef.current;
    if (!el) return;
    el.volume = volume;
  }, [volume]);

  function selectAndToggle(clip: DemoClip) {
    const el = audioRef.current;
    if (!el) return;

    if (activeId !== clip.id) {
      setActiveId(clip.id);
      setCurrentTime(0);
      setDuration(clip.duration_s);
      el.src = clip.audio_url;
      el.load();
      el.play().then(() => setIsPlaying(true)).catch(() => setIsPlaying(false));
      return;
    }

    if (el.paused) {
      el.play().then(() => setIsPlaying(true)).catch(() => setIsPlaying(false));
    } else {
      el.pause();
      setIsPlaying(false);
    }
  }

  return (
    <div
      className="rounded-2xl border p-5 sm:p-6"
      style={{ backgroundColor: "var(--surface)", borderColor: "var(--border)" }}
    >
      <audio
        ref={audioRef}
        preload="none"
        src={activeClip?.audio_url}
        onTimeUpdate={() => {
          if (audioRef.current) setCurrentTime(audioRef.current.currentTime);
        }}
        onLoadedMetadata={() => {
          if (audioRef.current && Number.isFinite(audioRef.current.duration)) {
            setDuration(audioRef.current.duration);
          }
        }}
        onEnded={() => setIsPlaying(false)}
        onPause={() => setIsPlaying(false)}
        onPlay={() => setIsPlaying(true)}
      />

      <div className="flex flex-wrap items-center justify-between gap-3">
        <div>
          <h3 className="text-lg font-bold tracking-tight" style={{ color: "var(--text)" }}>
            Offline AI Voice Showcase
          </h3>
          <p className="text-xs" style={{ color: "var(--muted)" }}>
            Real audio rendered locally on Apple M5 Silicon with zero cloud calls. Click any track to play.
          </p>
        </div>

        <div className="flex flex-wrap gap-1.5">
          {CATEGORIES.map((cat) => {
            const active = category === cat;
            return (
              <button
                key={cat}
                type="button"
                onClick={() => setCategory(cat)}
                className="rounded-lg border px-2.5 py-1 text-xs font-semibold transition"
                style={{
                  borderColor: active ? "var(--accent)" : "var(--border)",
                  backgroundColor: active ? "var(--elevated)" : "var(--bg2)",
                  color: active ? "var(--accent)" : "var(--muted)",
                }}
              >
                {cat}
              </button>
            );
          })}
        </div>
      </div>

      {/* Active Scrubber Bar */}
      {activeClip && (
        <div
          className="mt-4 rounded-xl border p-4"
          style={{ backgroundColor: "var(--bg2)", borderColor: "var(--border)" }}
        >
          <div className="flex flex-wrap items-center justify-between gap-2">
            <div>
              <div className="flex items-center gap-2">
                <span className="text-sm font-bold" style={{ color: "var(--text)" }}>
                  {activeClip.title}
                </span>
                <span
                  className="rounded-md px-2 py-0.5 font-mono text-[10px] font-semibold"
                  style={{ backgroundColor: "var(--elevated)", color: "var(--accent)" }}
                >
                  {activeClip.model}
                </span>
              </div>
              <p className="mt-1 text-xs" style={{ color: "var(--muted)" }}>
                &ldquo;{activeClip.resolved_script || activeClip.script}&rdquo;
              </p>
            </div>
            <span className="font-mono text-[11px]" style={{ color: "var(--accent2)" }}>
              Rendered in {activeClip.synthesis_s}s ({activeClip.runtime})
            </span>
          </div>

          <div className="mt-3 flex items-center gap-3">
            <button
              type="button"
              onClick={() => selectAndToggle(activeClip)}
              aria-label={isPlaying ? "Pause sample" : "Play sample"}
              className="flex h-9 w-9 shrink-0 items-center justify-center rounded-full font-semibold"
              style={{ backgroundColor: "var(--accent)", color: "var(--accent-fg)" }}
            >
              {isPlaying ? <Pause className="h-4 w-4" /> : <Play className="h-4 w-4" />}
            </button>

            <span className="w-10 font-mono text-[11px] tabular-nums" style={{ color: "var(--muted)" }}>
              {fmtTime(currentTime)}
            </span>

            <input
              type="range"
              aria-label="Seek timeline"
              min={0}
              max={duration || activeClip.duration_s || 1}
              step={0.05}
              value={currentTime}
              onChange={(e) => {
                const t = parseFloat(e.target.value);
                setCurrentTime(t);
                if (audioRef.current) audioRef.current.currentTime = t;
              }}
              className="flex-1 accent-[var(--accent)]"
            />

            <span className="w-10 text-right font-mono text-[11px] tabular-nums" style={{ color: "var(--muted)" }}>
              {fmtTime(duration || activeClip.duration_s)}
            </span>

            <div className="hidden items-center gap-1.5 sm:flex">
              <Volume2 className="h-4 w-4" style={{ color: "var(--muted)" }} />
              <input
                type="range"
                aria-label="Playback volume"
                min={0}
                max={1}
                step={0.05}
                value={volume}
                onChange={(e) => setVolume(parseFloat(e.target.value))}
                className="w-20 accent-[var(--accent)]"
              />
            </div>
          </div>

          <div className="mt-2.5 flex items-center gap-1.5 text-[11px]" style={{ color: "var(--muted)" }}>
            <ShieldCheck className="h-3.5 w-3.5 shrink-0" style={{ color: "var(--accent)" }} />
            <span>{activeClip.disclosure}</span>
          </div>
        </div>
      )}

      {/* Track List */}
      <div className="mt-4 grid gap-2.5 sm:grid-cols-2 lg:grid-cols-3">
        {visible.map((clip) => {
          const isCurrent = clip.id === activeClip?.id;
          return (
            <button
              key={clip.id}
              type="button"
              onClick={() => selectAndToggle(clip)}
              className="flex flex-col justify-between rounded-xl border p-3.5 text-left transition"
              style={{
                backgroundColor: isCurrent ? "var(--elevated)" : "var(--bg2)",
                borderColor: isCurrent ? "var(--accent)" : "var(--border)",
              }}
            >
              <div>
                <div className="flex items-center justify-between gap-2">
                  <span className="text-xs font-bold" style={{ color: "var(--text)" }}>
                    {clip.title}
                  </span>
                  <span
                    className="flex h-7 w-7 shrink-0 items-center justify-center rounded-full border"
                    style={{
                      borderColor: isCurrent ? "var(--accent)" : "var(--border)",
                      color: isCurrent ? "var(--accent)" : "var(--muted)",
                    }}
                  >
                    {isCurrent && isPlaying ? <Pause className="h-3.5 w-3.5" /> : <Play className="h-3.5 w-3.5" />}
                  </span>
                </div>
                <p className="mt-1 line-clamp-2 text-[11px]" style={{ color: "var(--muted)" }}>
                  {clip.resolved_script || clip.script}
                </p>
              </div>
              <div className="mt-3 flex items-center justify-between gap-2 font-mono text-[10px]">
                <span style={{ color: "var(--accent)" }}>{clip.category}</span>
                <span style={{ color: "var(--muted)" }}>
                  {clip.duration_s}s · {clip.license.split(";")[0]}
                </span>
              </div>
            </button>
          );
        })}
      </div>
    </div>
  );
}
