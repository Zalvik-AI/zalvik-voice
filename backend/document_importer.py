"""Safe, streaming-friendly Document-to-Audio importer (.txt, .md, .docx, .epub, .pdf)."""
from __future__ import annotations

import html
import re
import shutil
import subprocess
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

_HTML_TAG_RE = re.compile(r"<[^>]+>")


def _split_paragraphs_into_chapters(raw_text: str, default_title: str = "Chapter 1", max_chars: int = 3500) -> list[dict]:
    blocks = [b.strip() for b in re.split(r"\n\s*\n+", raw_text) if b.strip()]
    chapters: list[dict] = []
    cur_title = default_title
    cur_body: list[str] = []
    cur_len = 0

    def flush() -> None:
        nonlocal cur_body, cur_len
        if cur_body:
            chapters.append({"title": cur_title, "text": "\n\n".join(cur_body)})
            cur_body = []
            cur_len = 0

    for blk in blocks:
        if blk.startswith("#"):
            flush()
            lines = blk.splitlines()
            cur_title = lines[0].lstrip("# ").strip()[:80] or f"Chapter {len(chapters) + 1}"
            rest = "\n".join(lines[1:]).strip()
            if rest:
                cur_body.append(rest)
                cur_len = len(rest)
            continue

        if cur_len + len(blk) > max_chars and cur_body:
            flush()
            cur_title = f"Part {len(chapters) + 1}"
        cur_body.append(blk)
        cur_len += len(blk)

    flush()
    return chapters or [{"title": default_title, "text": raw_text.strip()}]


def _read_docx(path: Path) -> str:
    with zipfile.ZipFile(path, "r") as zf:
        if "word/document.xml" not in zf.namelist():
            raise ValueError("Invalid DOCX archive: word/document.xml not found.")
        xml_bytes = zf.read("word/document.xml")
    root = ET.fromstring(xml_bytes)
    paras = []
    for p in root.iter():
        if p.tag.endswith("}p"):
            texts = [t.text for t in p.iter() if t.tag.endswith("}t") and t.text]
            line = "".join(texts).strip()
            if line:
                paras.append(line)
    return "\n\n".join(paras)


def _read_epub(path: Path) -> list[dict]:
    chapters: list[dict] = []
    with zipfile.ZipFile(path, "r") as zf:
        html_members = sorted(
            [m for m in zf.namelist() if m.lower().endswith((".xhtml", ".html", ".htm")) and "toc" not in m.lower()]
        )
        for idx, member in enumerate(html_members, start=1):
            raw = zf.read(member).decode("utf-8", errors="replace")
            title_m = re.search(r"<title[^>]*>(.*?)</title>|<h1[^>]*>(.*?)</h1>", raw, flags=re.IGNORECASE | re.DOTALL)
            title = ""
            if title_m:
                title = html.unescape(_HTML_TAG_RE.sub("", title_m.group(1) or title_m.group(2) or "")).strip()
            # Drop scripts/styles and extract clean prose
            cleaned = re.sub(r"<(script|style)[^>]*>.*?</\1>", " ", raw, flags=re.IGNORECASE | re.DOTALL)
            cleaned = re.sub(r"</(p|div|h1|h2|h3|li|br)\s*>", "\n", cleaned, flags=re.IGNORECASE)
            cleaned = html.unescape(_HTML_TAG_RE.sub(" ", cleaned))
            cleaned = re.sub(r"[ \t]+", " ", cleaned)
            cleaned = re.sub(r"\n{3,}", "\n\n", cleaned).strip()
            if len(cleaned) >= 20:
                chapters.append({"title": title[:80] or f"Chapter {idx}", "text": cleaned})
    return chapters


def _read_pdf(path: Path) -> str:
    pdftotext = shutil.which("pdftotext")
    if pdftotext:
        proc = subprocess.run([pdftotext, str(path), "-"], capture_output=True, text=True)
        if proc.returncode == 0 and proc.stdout.strip():
            return proc.stdout
    for mod in ("pypdf", "PyPDF2"):
        try:
            lib = __import__(mod)
            reader = lib.PdfReader(str(path))
            return "\n\n".join((p.extract_text() or "").strip() for p in reader.pages)
        except Exception:
            continue
    raise RuntimeError("PDF extraction requires poppler (`pdftotext`) or Python `pypdf`.")


def extract_chapters_from_document(path_str: str, max_chars_per_chapter: int = 3500) -> list[dict]:
    """Import TXT, MD, DOCX, EPUB, or PDF safely into structured audiobook chapters."""
    p = Path(path_str).expanduser().resolve()
    if not p.exists():
        raise FileNotFoundError(f"Document not found: {p}")
    ext = p.suffix.lower()

    if ext in (".txt", ".md", ".markdown"):
        return _split_paragraphs_into_chapters(p.read_text(encoding="utf-8", errors="replace"), p.stem, max_chars_per_chapter)
    if ext == ".docx":
        return _split_paragraphs_into_chapters(_read_docx(p), p.stem, max_chars_per_chapter)
    if ext == ".epub":
        ep_chaps = _read_epub(p)
        if not ep_chaps:
            raise ValueError("EPUB contained no readable text chapters.")
        return ep_chaps
    if ext == ".pdf":
        return _split_paragraphs_into_chapters(_read_pdf(p), p.stem, max_chars_per_chapter)
    raise ValueError(f"Unsupported document format '{ext}'. Supported: .txt, .md, .docx, .epub, .pdf")
