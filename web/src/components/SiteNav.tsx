"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useEffect, useState } from "react";
import { Menu, Monitor, Moon, Sun, X } from "lucide-react";
import ZLogoMark from "./ZLogoMark";

type ThemeChoice = "system" | "dark" | "light";

const NAV_LINKS = [
  { href: "/", label: "Overview" },
  { href: "/workstation", label: "Workstation" },
  { href: "/downloads", label: "Downloads" },
  { href: "/models", label: "Models" },
  { href: "/benchmarks", label: "Benchmarks" },
  { href: "/docs", label: "Docs" },
  { href: "/community", label: "Community" },
];

export default function SiteNav() {
  const pathname = usePathname();
  const [theme, setTheme] = useState<ThemeChoice>("system");
  const [mobileOpen, setMobileOpen] = useState(false);

  useEffect(() => {
    const saved = (localStorage.getItem("zalvik_theme") as ThemeChoice | null) || "system";
    setTheme(saved);
    if (saved === "system") {
      document.documentElement.removeAttribute("data-theme");
    } else {
      document.documentElement.setAttribute("data-theme", saved);
    }
  }, []);

  function updateTheme(next: ThemeChoice) {
    setTheme(next);
    if (next === "system") {
      document.documentElement.removeAttribute("data-theme");
    } else {
      document.documentElement.setAttribute("data-theme", next);
    }
    localStorage.setItem("zalvik_theme", next);
  }

  return (
    <header
      className="sticky top-0 z-40 border-b backdrop-blur-md"
      style={{ backgroundColor: "color-mix(in srgb, var(--bg) 88%, transparent)", borderColor: "var(--border)" }}
    >
      <div className="mx-auto flex max-w-6xl items-center justify-between gap-4 px-4 py-3 sm:px-6">
        <Link href="/" className="flex items-center gap-2.5">
          <ZLogoMark size={32} />
          <div className="leading-tight">
            <span className="block text-sm font-bold tracking-tight" style={{ color: "var(--text)" }}>
              Zalvik Voice
            </span>
            <span className="block font-mono text-[10px]" style={{ color: "var(--accent)" }}>
              AGPL-3.0 · Local AI Audio
            </span>
          </div>
        </Link>

        <nav className="hidden items-center gap-1 md:flex" aria-label="Primary Navigation">
          {NAV_LINKS.map((item) => {
            const active = pathname === item.href || (item.href !== "/" && pathname?.startsWith(item.href));
            return (
              <Link
                key={item.href}
                href={item.href}
                className="rounded-lg px-3 py-1.5 text-xs font-semibold transition"
                style={{
                  backgroundColor: active ? "var(--elevated)" : "transparent",
                  color: active ? "var(--accent)" : "var(--muted)",
                }}
              >
                {item.label}
              </Link>
            );
          })}
        </nav>

        <div className="flex items-center gap-2">
          <div
            className="hidden items-center gap-0.5 rounded-lg border p-0.5 sm:flex"
            style={{ borderColor: "var(--border)", backgroundColor: "var(--surface)" }}
            role="group"
            aria-label="Theme Switcher"
          >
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
                  onClick={() => updateTheme(id)}
                  title={`Theme: ${label}`}
                  className="flex items-center gap-1 rounded-md px-2 py-1 text-[11px] font-medium"
                  style={{
                    backgroundColor: active ? "var(--elevated)" : "transparent",
                    color: active ? "var(--accent)" : "var(--muted)",
                  }}
                >
                  <Icon className="h-3.5 w-3.5" />
                  <span className="hidden lg:inline">{label}</span>
                </button>
              );
            })}
          </div>

          <Link
            href="/downloads"
            className="hidden rounded-lg px-3 py-1.5 text-xs font-semibold sm:inline-flex"
            style={{ backgroundColor: "var(--accent)", color: "var(--accent-fg)" }}
          >
            Release status
          </Link>

          <button
            type="button"
            onClick={() => setMobileOpen((v) => !v)}
            aria-label="Toggle Menu"
            className="rounded-lg border p-1.5 md:hidden"
            style={{ borderColor: "var(--border)", backgroundColor: "var(--surface)", color: "var(--text)" }}
          >
            {mobileOpen ? <X className="h-5 w-5" /> : <Menu className="h-5 w-5" />}
          </button>
        </div>
      </div>

      {mobileOpen && (
        <div
          className="border-t px-4 py-3 md:hidden"
          style={{ borderColor: "var(--border)", backgroundColor: "var(--surface)" }}
        >
          <div className="grid grid-cols-2 gap-2">
            {NAV_LINKS.map((item) => {
              const active = pathname === item.href;
              return (
                <Link
                  key={item.href}
                  href={item.href}
                  onClick={() => setMobileOpen(false)}
                  className="rounded-lg border px-3 py-2 text-xs font-semibold"
                  style={{
                    borderColor: active ? "var(--accent)" : "var(--border)",
                    backgroundColor: active ? "var(--elevated)" : "var(--bg2)",
                    color: active ? "var(--accent)" : "var(--text)",
                  }}
                >
                  {item.label}
                </Link>
              );
            })}
          </div>
          <div className="mt-3 flex items-center justify-between gap-2 pt-2 border-t" style={{ borderColor: "var(--border)" }}>
            <span className="text-xs font-medium" style={{ color: "var(--muted)" }}>Theme</span>
            <div className="flex gap-1">
              {(["system", "dark", "light"] as const).map((t) => (
                <button
                  key={t}
                  type="button"
                  onClick={() => updateTheme(t)}
                  className="rounded-md border px-2.5 py-1 text-xs capitalize"
                  style={{
                    borderColor: theme === t ? "var(--accent)" : "var(--border)",
                    color: theme === t ? "var(--accent)" : "var(--muted)",
                  }}
                >
                  {t}
                </button>
              ))}
            </div>
          </div>
        </div>
      )}
    </header>
  );
}
