import type { MetadataRoute } from "next";

export default function robots(): MetadataRoute.Robots {
  return {
    rules: [
      {
        userAgent: "*",
        allow: "/",
      },
    ],
    sitemap: "https://zalvik-voice.vercel.app/sitemap.xml",
    host: "https://zalvik-voice.vercel.app",
  };
}
