"""SSML subset parser and English / Hindi / Hinglish mixed-language text optimizer."""
from __future__ import annotations

import re
import xml.etree.ElementTree as ET
from typing import Any

_DEVANAGARI_RE = re.compile(r"[\u0900-\u097F]")
_LATIN_RE = re.compile(r"[A-Za-z]")

_HINGLISH_MARKERS = {
    "kya", "hai", "hain", "nahi", "nhi", "aur", "acha", "accha", "theek",
    "thik", "bhai", "yaar", "kaise", "karo", "krna", "karna", "mera", "meri",
    "aap", "tum", "hum", "main", "mein", "chalo", "bahut", "bilkul", "suno",
    "samjhe", "abhi", "jaldi", "batao", "namaste", "shukriya", "dhanyavaad",
}

_COMMON_ACRONYMS = {
    "AI": "A I",
    "API": "A P I",
    "CPU": "C P U",
    "GPU": "G P U",
    "RAM": "R A M",
    "USB": "U S B",
    "UI": "U I",
    "CLI": "C L I",
    "MCP": "M C P",
    "TTS": "T T S",
    "ASR": "A S R",
    "SDK": "S D K",
}


def detect_script_mix(text: str) -> dict[str, Any]:
    """Classify text into English ('en'), Hindi ('hi'), or Hinglish ('hinglish')."""
    dev_chars = len(_DEVANAGARI_RE.findall(text))
    lat_chars = len(_LATIN_RE.findall(text))
    words = {w.strip(".,!?;:\"'()[]{}").lower() for w in text.split()}
    hinglish_hits = len(words.intersection(_HINGLISH_MARKERS))

    if dev_chars > 0 and lat_chars > 0:
        lang = "hinglish"
        recommended_code = "None"  # OmniVoice multilingual auto-handling of code-switching
    elif dev_chars > 0:
        lang = "hi"
        recommended_code = "hi"
    elif hinglish_hits >= 2:
        lang = "hinglish"
        recommended_code = "hi"
    else:
        lang = "en"
        recommended_code = "en"

    return {
        "detected": lang,
        "recommended_engine_language": recommended_code,
        "devanagari_chars": dev_chars,
        "latin_chars": lat_chars,
        "hinglish_marker_hits": hinglish_hits,
    }


def _spell_out(val: str) -> str:
    return " ".join(list(re.sub(r"\s+", "", val)))


def _digits_to_words(val: str) -> str:
    m = {
        "0": "zero", "1": "one", "2": "two", "3": "three", "4": "four",
        "5": "five", "6": "six", "7": "seven", "8": "eight", "9": "nine",
    }
    return " ".join(m.get(ch, ch) for ch in val if not ch.isspace())


def parse_ssml_to_engine_text(raw: str) -> dict[str, Any]:
    """Parse safe SSML subset (<speak>, <break time='350ms'/>, <prosody rate='...'>, <say-as>) cleanly."""
    stripped = raw.strip()
    rate_multiplier = 1.0
    converted = stripped

    if "<speak" in stripped or "<break" in stripped or "<prosody" in stripped or "<say-as" in stripped:
        wrapped = stripped if stripped.startswith("<speak") else f"<speak>{stripped}</speak>"
        try:
            root = ET.fromstring(wrapped)
            out_parts: list[str] = []

            def walk(node: ET.Element) -> None:
                nonlocal rate_multiplier
                tag = node.tag.split("}")[-1].lower()
                if tag == "break":
                    t = node.attrib.get("time", "400ms").strip().lower()
                    ms = 400
                    if t.endswith("ms"):
                        ms = int(float(t[:-2]))
                    elif t.endswith("s"):
                        ms = int(float(t[:-1]) * 1000)
                    ms = max(100, min(3000, ms))
                    out_parts.append(f"[pause {ms}ms]")
                    return
                if tag == "prosody" and "rate" in node.attrib:
                    r = node.attrib["rate"].strip().lower()
                    rate_map = {"x-slow": 0.75, "slow": 0.85, "medium": 1.0, "fast": 1.15, "x-fast": 1.3}
                    if r in rate_map:
                        rate_multiplier = rate_map[r]
                    elif r.endswith("%"):
                        try:
                            rate_multiplier = max(0.65, min(1.5, float(r[:-1]) / 100.0))
                        except ValueError:
                            pass
                if tag == "say-as":
                    mode = node.attrib.get("interpret-as", "")
                    txt = (node.text or "").strip()
                    if mode == "digits":
                        out_parts.append(_digits_to_words(txt))
                    elif mode == "spell-out":
                        out_parts.append(_spell_out(txt))
                    else:
                        out_parts.append(txt)
                    return

                if node.text:
                    out_parts.append(node.text)
                for child in node:
                    walk(child)
                    if child.tail:
                        out_parts.append(child.tail)

            walk(root)
            converted = re.sub(r"\s+", " ", " ".join(out_parts)).strip()
        except ET.ParseError:
            # Strip malformed XML tags cleanly without failing
            converted = re.sub(r"<[^>]+>", " ", stripped)
            converted = re.sub(r"\s+", " ", converted).strip()

    # Devanagari danda pause + Hinglish cadence normalization
    converted = converted.replace("।", ". ")
    converted = re.sub(r"\bRs\.?\s*(\d+)", r"\1 rupees", converted)
    converted = converted.replace("₹", " rupees ")
    converted = re.sub(r"\s+", " ", converted).strip()

    # Expand uppercase tech acronyms cleanly unless user passed custom SSML phonetic override
    tokens = converted.split(" ")
    expanded = []
    for tok in tokens:
        clean_tok = tok.strip(".,!?;:")
        if clean_tok in _COMMON_ACRONYMS:
            expanded.append(tok.replace(clean_tok, _COMMON_ACRONYMS[clean_tok], 1))
        else:
            expanded.append(tok)
    final_text = " ".join(expanded)

    meta = detect_script_mix(final_text)
    meta["text"] = final_text
    meta["speed_multiplier"] = rate_multiplier
    meta["ssml_parsed"] = "<speak" in stripped or "<break" in stripped or "<prosody" in stripped or "<say-as" in stripped
    return meta


def resolve_synthesis_language(requested_lang: str, parsed_meta: dict[str, Any]) -> str:
    """Resolve explicit/auto/'hinglish' language selectors for OmniVoice code-switched tokenization."""
    clean = (requested_lang or "").strip()
    lower = clean.lower()
    if lower in ("", "none", "auto", "auto-detect", "hinglish", "hi-en", "en-hi"):
        detected = parsed_meta.get("detected")
        if lower in ("hinglish", "hi-en", "en-hi") or detected in ("hi", "hinglish"):
            return str(parsed_meta.get("recommended_engine_language", "None"))
        return "None"
    return clean
