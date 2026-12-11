import type { MetadataRoute } from "next";

const BASE_URL = "https://zalvik-voice.vercel.app";

export default function sitemap(): MetadataRoute.Sitemap {
  const routes = ["/", "/workstation", "/downloads", "/models", "/docs", "/benchmarks", "/community"];
  const now = new Date("2026-12-07T00:00:00Z");
  return routes.map((route) => ({
    url: `${BASE_URL}${route === "/" ? "" : route}`,
    lastModified: now,
    changeFrequency: route === "/" ? "weekly" : "monthly",
    priority: route === "/" ? 1.0 : route === "/downloads" || route === "/workstation" ? 0.9 : 0.8,
  }));
}
