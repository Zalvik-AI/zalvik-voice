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

NANO_BANANA_DIR = BRAND / "nano-banana"
NB_APPICON = NANO_BANANA_DIR / "zalvik_zv_appicon_1797080265783.jpg"
NB_SYMBOL = NANO_BANANA_DIR / "zalvik_zv_symbol_1797080333137.jpg"
NB_BANNER = NANO_BANANA_DIR / "zalvik_zv_banner_1797080313096.jpg"

# Cleanly traced geometric polygons matching the Nano Banana 3 interlocking ZV + Speech Beam + Acoustic Arcs design
ZV_PATH = "M117,129 L281,129 L322,195 L316,253 L310,228 L300,209 L290,195 L266,174 L176,287 L245,288 L279,342 L379,169 L440,169 L317,382 L271,382 L243,338 L72,338 L198,180 L81,180 Z"
BEAM_PATH = "M241,234 L249,241 L254,250 L256,258 L255,271 L212,271 Z"
ARC_INNER_PATH = "M253,218 L260,222 L266,229 L272,238 L276,251 L276,273 L267,292 L263,286 L269,270 L269,254 L262,236 L250,223 Z"
ARC_OUTER_PATH = "M266,203 L270,205 L278,213 L287,226 L293,240 L296,255 L296,268 L293,283 L287,298 L279,310 L274,303 L281,294 L287,280 L289,269 L289,255 L285,239 L281,229 L272,217 L262,208 Z"

COLORS = {
    "dark": {
        "bg": "#0B1120",
        "bg2": "#111827",
        "surface": "#162033",
        "elevated": "#1E293B",
        "mark": "#F1F5F9",
        "beam": "#84CC16",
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
        "mark": "#0F172A",
        "beam": "#65A30D",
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
        "mark": "#FFFFFF",
        "beam": "#CBD5E1",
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
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" fill="none">
  {tile}
  <path d="{ZV_PATH}" fill="{c['mark']}"/>
  <path d="{BEAM_PATH}" fill="{c['beam']}"/>
  <path d="{ARC_INNER_PATH}" fill="{c['accent']}"/>
  <path d="{ARC_OUTER_PATH}" fill="{c['accent']}"/>
</svg>
"""


def horizontal_logo_svg(variant: str = "dark") -> str:
    c = COLORS[variant]
    return f"""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 960 220" fill="none">
  <rect width="960" height="220" rx="24" fill="{c['bg']}"/>
  <g transform="translate(36, 26) scale(0.328)">
    <rect x="32" y="32" width="448" height="448" rx="102" fill="{c['bg']}" stroke="{c['border']}" stroke-width="6"/>
    <rect x="50" y="50" width="412" height="412" rx="84" fill="{c['surface']}"/>
    <path d="{ZV_PATH}" fill="{c['mark']}"/>
    <path d="{BEAM_PATH}" fill="{c['beam']}"/>
    <path d="{ARC_INNER_PATH}" fill="{c['accent']}"/>
    <path d="{ARC_OUTER_PATH}" fill="{c['accent']}"/>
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
  <path d="M740 245H855L878 168L906 278L934 128L964 256L994 192L1022 232H1186" stroke="{c['accent']}" stroke-opacity="0.45" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"/>
  <g transform="translate(88, 76) scale(0.41)">
    <rect x="32" y="32" width="448" height="448" rx="102" fill="{c['bg']}" stroke="{c['border']}" stroke-width="6"/>
    <rect x="50" y="50" width="412" height="412" rx="84" fill="{c['elevated']}"/>
    <path d="{ZV_PATH}" fill="{c['mark']}"/>
    <path d="{BEAM_PATH}" fill="{c['beam']}"/>
    <path d="{ARC_INNER_PATH}" fill="{c['accent']}"/>
    <path d="{ARC_OUTER_PATH}" fill="{c['accent']}"/>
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
    return f"""<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="512"
    android:viewportHeight="512">
    <path
        android:fillColor="#F1F5F9"
        android:pathData="{ZV_PATH}" />
    <path
        android:fillColor="#84CC16"
        android:pathData="{BEAM_PATH}" />
    <path
        android:fillColor="#2DD4BF"
        android:pathData="{ARC_INNER_PATH}" />
    <path
        android:fillColor="#2DD4BF"
        android:pathData="{ARC_OUTER_PATH}" />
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


def _squircle_mask(box_size: int, radius: int) -> Image.Image:
    # Supersample 4x for razor-smooth anti-aliased squircle mask
    hi = box_size * 4
    mask = Image.new("L", (hi, hi), 0)
    d = ImageDraw.Draw(mask)
    d.rounded_rectangle([0, 0, hi - 1, hi - 1], radius=radius * 4, fill=255)
    return mask.resize((box_size, box_size), Image.Resampling.LANCZOS)


def render_nano_banana_masters(dark_out: Path, light_out: Path, mono_out: Path) -> None:
    if not (NB_APPICON.exists() and NB_SYMBOL.exists()):
        render_mark_png("dark", dark_out, 1024)
        render_mark_png("light", light_out, 1024)
        render_mark_png("mono", mono_out, 1024)
        return

    import numpy as np

    # 1. Dark squircle master from Nano Banana app icon (inner badge bbox 170..853)
    raw_dark = Image.open(NB_APPICON).convert("RGBA")
    tile = raw_dark.crop((170, 170, 853, 853)).resize((920, 920), Image.Resampling.LANCZOS)
    mask = _squircle_mask(920, 206)
    canvas_dark = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    tile.putalpha(mask)
    canvas_dark.paste(tile, (52, 52), tile)
    dark_out.parent.mkdir(parents=True, exist_ok=True)
    canvas_dark.save(dark_out)

    # 2. Light squircle master from Nano Banana light ZV symbol (pure white -> transparent cutout on clean card)
    raw_light = Image.open(NB_SYMBOL).convert("RGBA")
    arr = np.asarray(raw_light).copy()
    # Soft alpha matte removing near-white studio canvas cleanly
    whiteness = np.minimum(np.minimum(arr[:, :, 0], arr[:, :, 1]), arr[:, :, 2])
    alpha = np.clip((250.0 - whiteness) * (255.0 / 28.0), 0, 255).astype(np.uint8)
    arr[:, :, 3] = alpha
    sym_rgba = Image.fromarray(arr, mode="RGBA").crop((238, 340, 786, 734))
    # Save standalone transparent cutout for banners/splash
    cutout_path = light_out.parent / "zalvik-symbol-light-transparent.png"
    sym_rgba.save(cutout_path)

    card_size = 920
    light_card = Image.new("RGBA", (card_size, card_size), (255, 255, 255, 255))
    d_l = ImageDraw.Draw(light_card)
    d_l.rounded_rectangle([2, 2, card_size - 3, card_size - 3], radius=206, fill=(255, 255, 255, 255), outline=(203, 213, 225, 255), width=6)
    target_w = 680
    target_h = int(sym_rgba.height * (target_w / sym_rgba.width))
    sym_resized = sym_rgba.resize((target_w, target_h), Image.Resampling.LANCZOS)
    light_card.paste(sym_resized, ((card_size - target_w) // 2, (card_size - target_h) // 2), sym_resized)
    light_card.putalpha(_squircle_mask(card_size, 206))
    canvas_light = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    canvas_light.paste(light_card, (52, 52), light_card)
    canvas_light.save(light_out)

    # 3. Monochrome dark squircle with pure white ZV + silver wave
    mono_arr = np.asarray(sym_resized).copy()
    is_accent = (mono_arr[:, :, 1] > 140) & (mono_arr[:, :, 0] < 190)
    mono_arr[:, :, 0] = np.where(is_accent, 203, 255)
    mono_arr[:, :, 1] = np.where(is_accent, 213, 255)
    mono_arr[:, :, 2] = np.where(is_accent, 225, 255)
    mono_sym = Image.fromarray(mono_arr, mode="RGBA")
    mono_card = Image.new("RGBA", (card_size, card_size), (11, 17, 32, 255))
    Draw_m = ImageDraw.Draw(mono_card)
    Draw_m.rounded_rectangle([2, 2, card_size - 3, card_size - 3], radius=206, fill=(11, 17, 32, 255), outline=(255, 255, 255, 110), width=6)
    mono_card.paste(mono_sym, ((card_size - target_w) // 2, (card_size - target_h) // 2), mono_sym)
    mono_card.putalpha(_squircle_mask(card_size, 206))
    canvas_mono = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    canvas_mono.paste(mono_card, (52, 52), mono_card)
    canvas_mono.save(mono_out)


def render_social_banners(mark_dark: Path, mark_light: Path) -> None:
    c = COLORS["dark"]
    if NB_BANNER.exists():
        raw_ban = Image.open(NB_BANNER).convert("RGB")
        # Tight crop around Nano Banana artwork (289..1054, 168..666) -> scale cleanly onto #0B111F canvases
        art = raw_ban.crop((240, 140, 1104, 686))
        bg_rgb = (11, 17, 31)

        # Primary GitHub README Banner (1280x540 — referenced directly in README.md as github-banner.png)
        gh_full = Image.new("RGB", (1280, 540), bg_rgb)
        scale_h = 500
        scale_w = int(art.width * (scale_h / art.height))
        art_full = art.resize((scale_w, scale_h), Image.Resampling.LANCZOS)
        gh_full.paste(art_full, ((1280 - scale_w) // 2, (540 - scale_h) // 2))
        gh_full.save(BRAND / "social" / "github-banner.png")

        # Compact 1280x360 banner
        gh_compact = Image.new("RGB", (1280, 360), bg_rgb)
        c_h = 330
        c_w = int(art.width * (c_h / art.height))
        art_cmp = art.resize((c_w, c_h), Image.Resampling.LANCZOS)
        gh_compact.paste(art_cmp, ((1280 - c_w) // 2, (360 - c_h) // 2))
        gh_compact.save(BRAND / "social" / "github-banner-1280x360.png")

        # Social OpenGraph 1280x640
        og = Image.new("RGB", (1280, 640), bg_rgb)
        og_h = 600
        og_w = int(art.width * (og_h / art.height))
        art_og = art.resize((og_w, og_h), Image.Resampling.LANCZOS)
        og.paste(art_og, ((1280 - og_w) // 2, (640 - og_h) // 2))
        og.save(BRAND / "social" / "social-preview-1280x640.png")
    else:
        # Vector fallback banner
        gh = Image.new("RGB", (1280, 540), _hex_rgb(c["bg"]))
        gh.save(BRAND / "social" / "github-banner.png")
        gh.resize((1280, 360)).save(BRAND / "social" / "github-banner-1280x360.png")
        gh.resize((1280, 640)).save(BRAND / "social" / "social-preview-1280x640.png")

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
    for sub in ("svg", "png", "macos", "windows", "linux", "android", "ios", "web", "installer", "splash", "social"):
        sub_dir = BRAND / sub
        if sub_dir.exists():
            shutil.rmtree(sub_dir)
        sub_dir.mkdir(parents=True, exist_ok=True)

    # 1. Master & variant SVGs
    (BRAND / "svg" / "zalvik-master.svg").write_text(mark_svg("dark"))
    for v in ("dark", "light", "mono"):
        (BRAND / "svg" / f"zalvik-mark-{v}.svg").write_text(mark_svg(v))
    (BRAND / "svg" / "logo-horizontal-dark.svg").write_text(horizontal_logo_svg("dark"))
    (BRAND / "svg" / "logo-horizontal-light.svg").write_text(horizontal_logo_svg("light"))
    (BRAND / "social" / "github-banner.svg").write_text(github_banner_svg())

    # 2. High-res master PNGs from Nano Banana 3 assets (or Swift vector fallback)
    dark_1024 = BRAND / "png" / "zalvik-mark-dark-1024.png"
    light_1024 = BRAND / "png" / "zalvik-mark-light-1024.png"
    mono_1024 = BRAND / "png" / "zalvik-mark-mono-1024.png"
    render_nano_banana_masters(dark_1024, light_1024, mono_1024)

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
    ios_rgb = Image.new("RGB", (1024, 1024), (11, 17, 31))
    ios_src = Image.open(NB_APPICON).convert("RGB").crop((170, 170, 853, 853)).resize((900, 900), Image.Resampling.LANCZOS) if NB_APPICON.exists() else master_dark.convert("RGB")
    ios_rgb.paste(ios_src, ((1024 - ios_src.width) // 2, (1024 - ios_src.height) // 2))
    ios_targets = [
        BRAND / "ios" / "AppIcon.appiconset",
        ROOT / "platforms" / "ios" / "ZalvikVoiceiOS" / "ZalvikVoiceiOS" / "Assets.xcassets" / "AppIcon.appiconset",
    ]
    ios_rgb.save(BRAND / "ios" / "AppIcon-1024.png")
    for appiconset in ios_targets:
        appiconset.mkdir(parents=True, exist_ok=True)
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
