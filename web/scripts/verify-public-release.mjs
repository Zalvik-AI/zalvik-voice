import { createHash } from "node:crypto";
import { readFile } from "node:fs/promises";

const enabled = process.env.NEXT_PUBLIC_VOICE_DOWNLOAD_ENABLED === "1";
if (enabled || process.argv.includes("--required")) {
  const manifest = JSON.parse(await readFile(new URL("../public/releases.json", import.meta.url)));
  const expected = `https://github.com/Zalvik-AI/zalvik-voice/releases/download/v${manifest.version}/Zalvik-Voice-${manifest.version}-arm64.dmg`;
  if (manifest.dmg_url !== expected || !/^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?$/.test(manifest.version)) {
    throw new Error("The release manifest must point to the matching Zalvik Voice GitHub release.");
  }
  if (!Number.isSafeInteger(manifest.size_bytes) || manifest.size_bytes <= 0 || !/^[a-f0-9]{64}$/.test(manifest.sha256)) {
    throw new Error("The release manifest must contain valid artifact size and SHA-256.");
  }
  const response = await fetch(expected, { signal: AbortSignal.timeout(30_000) });
  if (!response.ok || !response.body) throw new Error(`Public macOS release retrieval failed with HTTP ${response.status}.`);
  const digest = createHash("sha256");
  let bytes = 0;
  for await (const chunk of response.body) {
    bytes += chunk.byteLength;
    if (bytes > manifest.size_bytes) throw new Error("Public macOS release is larger than the manifest.");
    digest.update(chunk);
  }
  if (bytes !== manifest.size_bytes || digest.digest("hex") !== manifest.sha256) {
    throw new Error("Public macOS release does not match the manifest.");
  }
  console.log(`Verified public Zalvik Voice v${manifest.version} artifact (${bytes} bytes).`);
}
