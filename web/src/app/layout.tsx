import type { Metadata } from "next";
import { Inter, JetBrains_Mono } from "next/font/google";
import "./globals.css";
import SiteFooter from "@/components/SiteFooter";
import SiteNav from "@/components/SiteNav";
import { SITE_URL } from "@/data/siteData";

const inter = Inter({
  subsets: ["latin"],
  variable: "--font-inter",
  display: "swap",
});

const jetbrainsMono = JetBrains_Mono({
  subsets: ["latin"],
  variable: "--font-mono",
  display: "swap",
});

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: {
    default: "Zalvik Voice — Local-First AI Voice Cloning, Dubbing & Audio Studio",
    template: "%s · Zalvik Voice",
  },
  description:
    "Open-source, local-first AI speech synthesis, voice cloning, transcription, stem separation, and video dubbing powered by Apple Silicon MLX and ONNX.",
  manifest: "/manifest.webmanifest",
  icons: {
    icon: [
      { url: "/favicon.svg", type: "image/svg+xml" },
      { url: "/favicon.ico", sizes: "any" },
    ],
    apple: [{ url: "/apple-touch-icon.png", sizes: "180x180" }],
  },
  openGraph: {
    type: "website",
    url: SITE_URL,
    siteName: "Zalvik Voice",
    title: "Zalvik Voice — Your voice. Your device. Your creative freedom.",
    description:
      "100% private, AGPL-3.0 AI audio ecosystem running locally with Apple MLX GPU acceleration, ONNX, REST API, CLI, SDKs, and browser PWA.",
    images: [{ url: "/og-preview.png", width: 1280, height: 640, alt: "Zalvik Voice Workstation Preview" }],
  },
  twitter: {
    card: "summary_large_image",
    title: "Zalvik Voice — Open-Source Local AI Audio Studio",
    description:
      "Zero cloud uploads. Unlimited voice cloning, audiobooks, stems, transcription, and dubbing under GNU AGPL-3.0.",
    images: ["/og-preview.png"],
  },
};

const JSON_LD = [
  {
    "@context": "https://schema.org",
    "@type": "SoftwareApplication",
    name: "Zalvik Voice",
    applicationCategory: "MultimediaApplication",
    operatingSystem: "Web browser",
    license: "https://www.gnu.org/licenses/agpl-3.0.html",
    softwareVersion: "1.0.0",
    url: SITE_URL,
    offers: {
      "@type": "Offer",
      price: "0",
      priceCurrency: "USD",
    },
    description:
      "Local-first AI voice cloning, speech synthesis, stem separation, noise removal, audiobook generation, and video dubbing.",
  },
  {
    "@context": "https://schema.org",
    "@type": "Organization",
    name: "Zalvik",
    url: SITE_URL,
    logo: `${SITE_URL}/icon-512.png`,
  },
];

const THEME_INIT_SCRIPT = `(function(){try{var t=localStorage.getItem('zalvik_theme');if(t==='dark'||t==='light'){document.documentElement.setAttribute('data-theme',t);}}catch(e){}})();`;

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en" className={`${inter.variable} ${jetbrainsMono.variable}`} suppressHydrationWarning>
      <head>
        <meta name="theme-color" content="#0B1120" />
        <script dangerouslySetInnerHTML={{ __html: THEME_INIT_SCRIPT }} />
        <script
          type="application/ld+json"
          dangerouslySetInnerHTML={{ __html: JSON.stringify(JSON_LD) }}
        />
      </head>
      <body className="min-h-screen antialiased" style={{ backgroundColor: "var(--bg)", color: "var(--text)" }}>
        <SiteNav />
        <main className="min-h-[75vh]">{children}</main>
        <SiteFooter />
      </body>
    </html>
  );
}
