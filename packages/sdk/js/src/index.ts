export interface ZalvikClientOptions {
  baseUrl?: string;
  apiKey?: string;
}

export interface SpeechOptions {
  model?: string;
  voice?: string;
  language?: string;
  speed?: number;
  numSteps?: number;
  fxPreset?: string;
  responseFormat?: "wav" | "mp3" | "m4a" | "flac";
}

export interface VoiceDescriptor {
  id: string;
  label: string;
}

export interface TranscriptionResponse {
  text: string;
  language: string;
  segments?: Array<{ start: number; end: number; text: string }>;
}

export class ZalvikClient {
  private readonly baseUrl: string;
  private readonly apiKey?: string;

  constructor(options: ZalvikClientOptions = {}) {
    this.baseUrl = (options.baseUrl ?? "http://127.0.0.1:8765").replace(/\/+$/, "");
    this.apiKey = options.apiKey;
  }

  private headers(extra?: Record<string, string>): Record<string, string> {
    const out: Record<string, string> = { ...(extra ?? {}) };
    if (this.apiKey) {
      out["Authorization"] = `Bearer ${this.apiKey}`;
    }
    return out;
  }

  async health(): Promise<{ status: string; engine: string; platform: string; auth_required: boolean }> {
    const res = await fetch(`${this.baseUrl}/health`);
    if (!res.ok) throw new Error(`HTTP ${res.status}: ${await res.text()}`);
    return res.json();
  }

  async voices(): Promise<VoiceDescriptor[]> {
    const res = await fetch(`${this.baseUrl}/v1/voices`, { headers: this.headers() });
    if (!res.ok) throw new Error(`HTTP ${res.status}: ${await res.text()}`);
    const payload = (await res.json()) as { voices: VoiceDescriptor[] };
    return payload.voices ?? [];
  }

  async speak(input: string, options: SpeechOptions = {}): Promise<ArrayBuffer> {
    const res = await fetch(`${this.baseUrl}/v1/audio/speech`, {
      method: "POST",
      headers: this.headers({ "Content-Type": "application/json" }),
      body: JSON.stringify({
        model: options.model ?? "omnivoice-mlx",
        input,
        voice: options.voice ?? "kitten:Jasper",
        language: options.language ?? "None",
        speed: options.speed ?? 1.0,
        num_steps: options.numSteps ?? 32,
        fx_preset: options.fxPreset ?? "studio_clean",
        response_format: options.responseFormat ?? "wav",
      }),
    });
    if (!res.ok) throw new Error(`HTTP ${res.status}: ${await res.text()}`);
    return res.arrayBuffer();
  }

  async transcribe(file: Blob, filename = "audio.wav", model = "sherpa-parakeet-v3"): Promise<TranscriptionResponse> {
    const form = new FormData();
    form.append("file", file, filename);
    form.append("model", model);
    const res = await fetch(`${this.baseUrl}/v1/audio/transcriptions`, {
      method: "POST",
      headers: this.headers(),
      body: form,
    });
    if (!res.ok) throw new Error(`HTTP ${res.status}: ${await res.text()}`);
    return res.json();
  }
}
