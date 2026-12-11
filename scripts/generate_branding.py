#!/usr/bin/env python3
"""Generate unified, original Zalvik Voice Z + waveform branding assets across all target platforms."""
from __future__ import annotations

import json
import shutil
import subprocess
import tempfile
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
BRAND = ROOT / "assets" / "branding"
MAKE_ICON_SWIFT = ROOT / "scripts" / "make_icon.swift"

COLORS = {
    "dark": {
        "bg": "#0B1120",
        "bg2": "#111827",
        "surface": "#162033",
        "elevated": "#1E293B",
        "accent": "#2DD4BF",
        "accent2": "#60A5FA",
        "text": "#F1F5F9",
        "muted": "#94A3B8",
        "border": "#334155",
    },
    "light": {
        "bg": "#F8FAFC",
        "bg2": "#E2E8F0",
        "surface": "#FFFFFF",
        "elevated": "#F1F5F9",
        "accent": "#0F766E",
        "accent2": "#2563EB",
        "text": "#0F172A",
        "muted": "#475569",
        "border": "#CBD5E1",
    },
    "mono": {
        "bg": "#0B1120",
        "bg2": "#0B1120",
        "surface": "#0B1120",
        "elevated": "#111827",
        "accent": "#FFFFFF",
        "accent2": "#CBD5E1",
        "text": "#FFFFFF",
        "muted": "#CBD5E1",
        "border": "#FFFFFF",
    },
}


def mark_svg(variant: str = "dark", transparent_tile: bool = False) -> str:
    c = COLORS[variant]
    tile = "" if transparent_tile else (
        f'<rect x="32" y="32" width="448" height="448" rx="102" fill="{c["bg"]}" stroke="{c["border"]}" stroke-width="6"/>'
        f'<rect x="50" y="50" width="412" height="412" rx="84" fill="{c["surface"]}"/>'
    )
    cut_fill = "none"
    cut_stroke = c["surface"] if not transparent_tile else c["bg"]
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" fill="none">
  {tile}
  <path d="M136 146H376L144 366H376" stroke="{c['accent']}" stroke-width="40" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M92 256H158L194 194L236 322L280 176L322 298L356 236L382 256H420" stroke="{cut_stroke}" stroke-width="38" stroke-linecap="round" stroke-linejoin="round" fill="{cut_fill}"/>
  <path d="M92 256H158L194 194L236 322L280 176L322 298L356 236L382 256H420" stroke="{c['accent2']}" stroke-width="20" stroke-linecap="round" stroke-linejoin="round"/>
</svg>
"""


def horizontal_logo_svg(variant: str = "dark") -> str:
    c = COLORS[variant]
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 960 220" fill="none">
  <rect width="960" height="220" rx="24" fill="{c['bg']}"/>
  <g transform="translate(36, 26) scale(0.328)">
    <rect x="32" y="32" width="448" height="448" rx="102" fill="{c['bg']}" stroke="{c['border']}" stroke-width="6"/>
    <rect x="50" y="50" width="412" height="412" rx="84" fill="{c['surface']}"/>
    <path d="M136 146H376L144 366H376" stroke="{c['accent']}" stroke-width="40" stroke-linecap="round" stroke-linejoin="round"/>
    <path d="M92 256H158L194 194L236 322L280 176L322 298L356 236L382 256H420" stroke="{c['surface']}" stroke-width="38" stroke-linecap="round" stroke-linejoin="round"/>
    <path d="M92 256H158L194 194L236 322L280 176L322 298L356 236L382 256H420" stroke="{c['accent2']}" stroke-width="20" stroke-linecap="round" stroke-linejoin="round"/>
  </g>
  <text x="232" y="106" fill="{c['text']}" font-family="-apple-system, BlinkMacSystemFont, Inter, Helvetica, Arial, sans-serif" font-size="60" font-weight="700" letter-spacing="-1.5">Zalvik Voice</text>
  <text x="234" y="152" fill="{c['muted']}" font-family="-apple-system, BlinkMacSystemFont, Inter, Helvetica, Arial, sans-serif" font-size="25" font-weight="500">Local-First AI Audio &amp; Voice Workstation · AGPL-3.0</text>
</svg>
"""


def github_banner_svg() -> str:
    c = COLORS["dark"]
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1280 360" fill="none">
  <rect width="1280" height="360" fill="{c['bg']}"/>
  <rect x="24" y="24" width="1232" height="312" rx="22" fill="{c['surface']}" stroke="{c['border']}" stroke-width="2"/>
  <path d="M740 245H855L878 168L906 278L934 128L964 256L994 192L1022 232H1186" stroke="{c['elevated']}" stroke-width="14" stroke-linecap="round" stroke-linejoin="round"/>
  <path d="M740 245H855L878 168L906 278L934 128L964 256L994 192L1022 232H1186" stroke="{c['accent2']}" stroke-opacity="0.35" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
  <g transform="translate(88, 76) scale(0.41)">
    <rect x="32" y="32" width="448" height="448" rx="102" fill="{c['bg']}" stroke="{c['border']}" stroke-width="6"/>
    <rect x="50" y="50" width="412" height="412" rx="84" fill="{c['elevated']}"/>
    <path d="M136 146H376L144 366H376" stroke="{c['accent']}" stroke-width="40" stroke-linecap="round" stroke-linejoin="round"/>
    <path d="M92 256H158L194 194L236 322L280 176L322 298L356 236L382 256H420" stroke="{c['elevated']}" stroke-width="38" stroke-linecap="round" stroke-linejoin="round"/>
    <path d="M92 256H158L194 194L236 322L280 176L322 298L356 236L382 256H420" stroke="{c['accent2']}" stroke-width="20" stroke-linecap="round" stroke-linejoin="round"/>
  </g>
  <text x="342" y="160" fill="{c['text']}" font-family="-apple-system, BlinkMacSystemFont, Inter, Helvetica, Arial, sans-serif" font-size="68" font-weight="700" letter-spacing="-1.8">Zalvik Voice</text>
  <text x="344" y="212" fill="{c['muted']}" font-family="-apple-system, BlinkMacSystemFont, Inter, Helvetica, Arial, sans-serif" font-size="28" font-weight="500">Private local AI speech synthesis, voice cloning, ASR &amp; dubbing</text>
  <rect x="344" y="244" width="166" height="36" rx="18" fill="{c['elevated']}" stroke="{c['accent']}" stroke-width="1.5"/>
  <text x="370" y="268" fill="{c['accent']}" font-family="ui-monospace, SFMono-Regular, Menlo, monospace" font-size="16" font-weight="600">AGPL-3.0 OSS</text>
  <rect x="524" y="244" width="212" height="36" rx="18" fill="{c['elevated']}" stroke="{c['border']}" stroke-width="1.5"/>
  <text x="546" y="268" fill="{c['accent2']}" font-family="ui-monospace, SFMono-Regular, Menlo, monospace" font-size="16" font-weight="600">MLX · CUDA · CPU</text>
</svg>
"""


def android_adaptive_fg_xml() -> str:
    return """<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="512"
    android:viewportHeight="512">
    <path
        android:pathData="M148,158 L364,158 L154,354 L364,354"
        android:strokeWidth="38"
        android:strokeColor="#2DD4BF"
        android:strokeLineCap="round"
        android:strokeLineJoin="round" />
    <path
        android:pathData="M110,256 L168,256 L198,204 L238,312 L278,188 L318,292 L352,238 L374,256 L402,256"
        android:strokeWidth="22"
        android:strokeColor="#60A5FA"
        android:strokeLineCap="round"
        android:strokeLineJoin="round" />
</vector>
"""


def android_adaptive_bg_xml() -> str:
    return """<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
    <path
        android:fillColor="#0B1120"
        android:pathData="M0,0h108v108h-108z" />
</vector>
"""


def _load_font(size: int, bold: bool = True) -> ImageFont.ImageFont:
    candidates = [
        "/System/Library/Fonts/Supplemental/Arial Bold.ttf" if bold else "/System/Library/Fonts/Supplemental/Arial.ttf",
        "/System/Library/Fonts/Helvetica.ttc",
        "/System/Library/Fonts/SFNS.ttf",
    ]
    for c in candidates:
        if Path(c).exists():
            try:
                return ImageFont.truetype(c, size=size)
            except Exception:
                continue
    return ImageFont.load_default()


def _hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


def render_mark_png(variant: str, out_path: Path, size: int = 1024) -> None:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["swift", str(MAKE_ICON_SWIFT), str(out_path), variant, str(size)],
        check=True,
    )


def render_horizontal_logo_png(mark_png: Path, out_path: Path, variant: str = "dark") -> None:
    c = COLORS[variant]
    img = Image.new("RGBA", (1200, 320), _hex_rgb(c["bg"]) + (255,))
    mark = Image.open(mark_png).convert("RGBA").resize((220, 220), Image.Resampling.LANCZOS)
    img.paste(mark, (48, 50), mark)
    draw = ImageDraw.Draw(img)
    f_title = _load_font(74, bold=True)
    f_sub = _load_font(30, bold=False)
    draw.text((304, 86), "Zalvik Voice", fill=_hex_rgb(c["text"]), font=f_title)
    draw.text((306, 178), "Local-First AI Audio & Voice Workstation · AGPL-3.0", fill=_hex_rgb(c["muted"]), font=f_sub)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    img.save(out_path)


def render_social_banners(mark_dark: Path, mark_light: Path) -> None:
    c = COLORS["dark"]
    # GitHub Banner 1280x360
    gh = Image.new("RGB", (1280, 360), _hex_rgb(c["bg"]))
    draw = ImageDraw.Draw(gh)
    draw.rounded_rectangle([24, 24, 1256, 336], radius=22, fill=_hex_rgb(c["surface"]), outline=_hex_rgb(c["border"]), width=2)
    mark = Image.open(mark_dark).convert("RGBA").resize((210, 210), Image.Resampling.LANCZOS)
    gh.paste(mark, (84, 75), mark)
    draw.text((334, 102), "Zalvik Voice", fill=_hex_rgb(c["text"]), font=_load_font(72, bold=True))
    draw.text((336, 192), "Private local AI speech, voice cloning, ASR & dubbing", fill=_hex_rgb(c["muted"]), font=_load_font(30, bold=False))
    draw.rounded_rectangle([336, 246, 520, 286], radius=18, fill=_hex_rgb(c["elevated"]), outline=_hex_rgb(c["accent"]), width=2)
    draw.text((362, 255), "AGPL-3.0 OSS", fill=_hex_rgb(c["accent"]), font=_load_font(20, bold=True))
    draw.rounded_rectangle([538, 246, 780, 286], radius=18, fill=_hex_rgb(c["elevated"]), outline=_hex_rgb(c["border"]), width=2)
    draw.text((562, 255), "macOS · iOS · Web · Linux", fill=_hex_rgb(c["accent2"]), font=_load_font(20, bold=False))
    gh.save(BRAND / "social" / "github-banner-1280x360.png")

    # Social OpenGraph 1280x640
    og = Image.new("RGB", (1280, 640), _hex_rgb(c["bg"]))
    d2 = ImageDraw.Draw(og)
    d2.rounded_rectangle([40, 40, 1240, 600], radius=28, fill=_hex_rgb(c["surface"]), outline=_hex_rgb(c["border"]), width=2)
    mark_og = Image.open(mark_dark).convert("RGBA").resize((240, 240), Image.Resampling.LANCZOS)
    og.paste(mark_og, (110, 150), mark_og)
    d2.text((400, 178), "Zalvik Voice", fill=_hex_rgb(c["text"]), font=_load_font(86, bold=True))
    d2.text((404, 290), "Open-Source Local AI Audio Workstation", fill=_hex_rgb(c["accent"]), font=_load_font(36, bold=True))
    d2.text((404, 354), "Text-to-Speech · Voice Cloning · Dubbing · Stem Separation", fill=_hex_rgb(c["muted"]), font=_load_font(26, bold=False))
    d2.text((404, 424), "Offline privacy on Apple Silicon, NVIDIA CUDA, ROCm, & CPU", fill=_hex_rgb(c["text"]), font=_load_font(24, bold=False))
    og.save(BRAND / "social" / "social-preview-1280x640.png")

    # Splash Screens (Dark + Light)
    for var, m_img, fname in [("dark", mark_dark, "splash-dark-1280x720.png"), ("light", mark_light, "splash-light-1280x720.png")]:
        cv = COLORS[var]
        sp = Image.new("RGB", (1280, 720), _hex_rgb(cv["bg"]))
        ds = ImageDraw.Draw(sp)
        mk = Image.open(m_img).convert("RGBA").resize((200, 200), Image.Resampling.LANCZOS)
        sp.paste(mk, (540, 200), mk)
        ds.text((474, 426), "Zalvik Voice", fill=_hex_rgb(cv["text"]), font=_load_font(56, bold=True))
        ds.text((426, 496), "Initializing Local Audio Compute Engine...", fill=_hex_rgb(cv["muted"]), font=_load_font(24, bold=False))
        sp.save(BRAND / "splash" / fname)

    # Installer assets: Windows InnoSetup sidebar (164x314) & header (150x57) + macOS DMG background (680x440)
    inst_dir = BRAND / "installer"
    inst_dir.mkdir(parents=True, exist_ok=True)
    sidebar = Image.new("RGB", (164, 314), _hex_rgb(c["bg"]))
    dsb = ImageDraw.Draw(sidebar)
    dsb.rectangle([0, 0, 163, 313], fill=_hex_rgb(c["surface"]), outline=_hex_rgb(c["border"]))
    mk_sb = Image.open(mark_dark).convert("RGBA").resize((96, 96), Image.Resampling.LANCZOS)
    sidebar.paste(mk_sb, (34, 44), mk_sb)
    dsb.text((22, 160), "Zalvik Voice", fill=_hex_rgb(c["text"]), font=_load_font(21, bold=True))
    dsb.text((26, 192), "Local Audio AI", fill=_hex_rgb(c["accent"]), font=_load_font(15, bold=False))
    sidebar.save(inst_dir / "win-wizard-sidebar-164x314.png")
    sidebar.save(inst_dir / "win-wizard-sidebar-164x314.bmp")

    hdr = Image.new("RGB", (150, 57), _hex_rgb(c["surface"]))
    mk_h = Image.open(mark_dark).convert("RGBA").resize((42, 42), Image.Resampling.LANCZOS)
    hdr.paste(mk_h, (98, 7), mk_h)
    ImageDraw.Draw(hdr).text((12, 18), "ZALVIK", fill=_hex_rgb(c["accent"]), font=_load_font(18, bold=True))
    hdr.save(inst_dir / "win-wizard-header-150x57.png")
    hdr.save(inst_dir / "win-wizard-header-150x57.bmp")

    dmg = Image.new("RGB", (680, 440), _hex_rgb(c["bg"]))
    ddmg = ImageDraw.Draw(dmg)
    ddmg.rounded_rectangle([20, 20, 660, 420], radius=20, fill=_hex_rgb(c["surface"]), outline=_hex_rgb(c["border"]), width=2)
    mk_d = Image.open(mark_dark).convert("RGBA").resize((52, 52), Image.Resampling.LANCZOS)
    dmg.paste(mk_d, (46, 36), mk_d)
    ddmg.text((112, 42), "Zalvik Voice", fill=_hex_rgb(c["text"]), font=_load_font(28, bold=True))
    ddmg.text((112, 76), "Drag Zalvik Voice.app into Applications to install", fill=_hex_rgb(c["muted"]), font=_load_font(15, bold=False))
    ddmg.line([(260, 240), (420, 240)], fill=_hex_rgb(c["accent"]), width=4)
    ddmg.polygon([(420, 240), (404, 230), (404, 250)], fill=_hex_rgb(c["accent"]))
    dmg.save(inst_dir / "dmg-background-680x440.png")


def build_all() -> None:
    if BRAND.exists():
        shutil.rmtree(BRAND)
    for sub in ("svg", "png", "macos", "windows", "linux", "android", "ios", "web", "installer", "splash", "social"):
        (BRAND / sub).mkdir(parents=True, exist_ok=True)

    # 1. Master & variant SVGs
    (BRAND / "svg" / "zalvik-master.svg").write_text(mark_svg("dark"))
    for v in ("dark", "light", "mono"):
        (BRAND / "svg" / f"zalvik-mark-{v}.svg").write_text(mark_svg(v))
    (BRAND / "svg" / "logo-horizontal-dark.svg").write_text(horizontal_logo_svg("dark"))
    (BRAND / "svg" / "logo-horizontal-light.svg").write_text(horizontal_logo_svg("light"))
    (BRAND / "social" / "github-banner.svg").write_text(github_banner_svg())

    # 2. High-res master PNGs via CoreGraphics Swift renderer
    dark_1024 = BRAND / "png" / "zalvik-mark-dark-1024.png"
    light_1024 = BRAND / "png" / "zalvik-mark-light-1024.png"
    mono_1024 = BRAND / "png" / "zalvik-mark-mono-1024.png"
    render_mark_png("dark", dark_1024, 1024)
    render_mark_png("light", light_1024, 1024)
    render_mark_png("mono", mono_1024, 1024)

    master_dark = Image.open(dark_1024).convert("RGBA")
    master_light = Image.open(light_1024).convert("RGBA")
    master_mono = Image.open(mono_1024).convert("RGBA")

    for sz in (16, 32, 48, 64, 128, 256, 512):
        master_dark.resize((sz, sz), Image.Resampling.LANCZOS).save(BRAND / "png" / f"zalvik-mark-dark-{sz}.png")
        master_light.resize((sz, sz), Image.Resampling.LANCZOS).save(BRAND / "png" / f"zalvik-mark-light-{sz}.png")
        master_mono.resize((sz, sz), Image.Resampling.LANCZOS).save(BRAND / "png" / f"zalvik-mark-mono-{sz}.png")

    render_horizontal_logo_png(dark_1024, BRAND / "png" / "logo-horizontal-dark-1200x320.png", "dark")
    render_horizontal_logo_png(light_1024, BRAND / "png" / "logo-horizontal-light-1200x320.png", "light")

    # 3. macOS .icns
    with tempfile.TemporaryDirectory() as td:
        iconset = Path(td) / "AppIcon.iconset"
        iconset.mkdir()
        for sz in (16, 32, 128, 256, 512):
            master_dark.resize((sz, sz), Image.Resampling.LANCZOS).save(iconset / f"icon_{sz}x{sz}.png")
            master_dark.resize((sz * 2, sz * 2), Image.Resampling.LANCZOS).save(iconset / f"icon_{sz}x{sz}@2x.png")
        subprocess.run(["iconutil", "-c", "icns", str(iconset), "-o", str(BRAND / "macos" / "AppIcon.icns")], check=True)

    # 4. Windows multi-resolution .ico
    master_dark.save(
        BRAND / "windows" / "zalvik-voice.ico",
        format="ICO",
        sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)],
    )

    # 5. Linux freedesktop hicolor tree
    for sz in (16, 32, 48, 64, 128, 256, 512):
        dest = BRAND / "linux" / "hicolor" / f"{sz}x{sz}" / "apps"
        dest.mkdir(parents=True, exist_ok=True)
        master_dark.resize((sz, sz), Image.Resampling.LANCZOS).save(dest / "zalvik-voice.png")
    scal = BRAND / "linux" / "hicolor" / "scalable" / "apps"
    scal.mkdir(parents=True, exist_ok=True)
    shutil.copy2(BRAND / "svg" / "zalvik-master.svg", scal / "zalvik-voice.svg")

    # 6. Android adaptive vectors + mipmaps
    (BRAND / "android" / "drawable").mkdir(parents=True, exist_ok=True)
    (BRAND / "android" / "drawable" / "ic_launcher_foreground.xml").write_text(android_adaptive_fg_xml())
    (BRAND / "android" / "drawable" / "ic_launcher_background.xml").write_text(android_adaptive_bg_xml())
    for density, px in [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)]:
        mdir = BRAND / "android" / f"mipmap-{density}"
        mdir.mkdir(parents=True, exist_ok=True)
        master_dark.resize((px, px), Image.Resampling.LANCZOS).save(mdir / "ic_launcher.png")
    master_dark.resize((512, 512), Image.Resampling.LANCZOS).save(BRAND / "android" / "play-store-512.png")

    # 7. iOS 1024 opaque App Store Connect icon + Xcode AppIcon.appiconset
    appiconset = BRAND / "ios" / "AppIcon.appiconset"
    appiconset.mkdir(parents=True, exist_ok=True)
    ios_rgb = Image.new("RGB", (1024, 1024), _hex_rgb(COLORS["dark"]["bg"]))
    ios_rgb.paste(master_dark, (0, 0), master_dark)
    ios_rgb.save(BRAND / "ios" / "AppIcon-1024.png")
    ios_rgb.save(appiconset / "AppIcon-1024.png")
    (appiconset / "Contents.json").write_text(json.dumps({
        "images": [{"filename": "AppIcon-1024.png", "idiom": "universal", "platform": "ios", "size": "1024x1024"}],
        "info": {"author": "xcode", "version": 1},
    }, indent=2))

    # 8. Web favicons & PWA icons
    shutil.copy2(BRAND / "svg" / "zalvik-master.svg", BRAND / "web" / "favicon.svg")
    master_dark.save(BRAND / "web" / "favicon.ico", format="ICO", sizes=[(16, 16), (32, 32), (48, 48)])
    master_dark.resize((180, 180), Image.Resampling.LANCZOS).save(BRAND / "web" / "apple-touch-icon.png")
    master_dark.resize((192, 192), Image.Resampling.LANCZOS).save(BRAND / "web" / "icon-192.png")
    master_dark.resize((512, 512), Image.Resampling.LANCZOS).save(BRAND / "web" / "icon-512.png")

    # Sync web icons to Next.js web/public/ if present
    web_pub = ROOT / "web" / "public"
    if web_pub.exists():
        for fname in ("favicon.svg", "favicon.ico", "apple-touch-icon.png", "icon-192.png", "icon-512.png"):
            shutil.copy2(BRAND / "web" / fname, web_pub / fname)

    # 9. Installer, splash, social, GitHub banner
    render_social_banners(dark_1024, light_1024)
    if web_pub.exists():
        shutil.copy2(BRAND / "social" / "social-preview-1280x640.png", web_pub / "og-preview.png")

    print(f"Generated complete Zalvik Voice branding asset tree at {BRAND}")


if __name__ == "__main__":
    build_all()
