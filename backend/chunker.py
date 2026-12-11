"""Intelligent script chunking, inline [pause Xms] directives, and multi-speaker parsing."""
from __future__ import annotations

import re
from dataclasses import dataclass

_SENTENCE_SPLIT_RE = re.compile(r"(?<=[.!?。！？])\s+")
_CLAUSE_SPLIT_RE = re.compile(r"(?<=[,;:\-—，；：])\s+")
_PAUSE_RE = re.compile(r"\[pause\s+(\d+(?:\.\d+)?)\s*(ms|s)?\]", re.IGNORECASE)
_SPEAKER_LINE_RE = re.compile(r"^\[([^\]]+)\]\s*:\s*(.+)$")


@dataclass
class TextChunk:
    text: str
    pause_after_ms: int
    speaker: str = ""


def _split_long_sentence(sentence: str, max_chars: int) -> list[str]:
    if len(sentence) <= max_chars:
        return [sentence]
    clauses = [c.strip() for c in _CLAUSE_SPLIT_RE.split(sentence) if c.strip()]
    if len(clauses) <= 1:
        words = sentence.split()
        out: list[str] = []
        buf: list[str] = []
        cur_len = 0
        for w in words:
            add = len(w) + (1 if buf else 0)
            if buf and cur_len + add > max_chars:
                out.append(" ".join(buf))
                buf = [w]
                cur_len = len(w)
            else:
                buf.append(w)
                cur_len += add
        if buf:
            out.append(" ".join(buf))
        return out

    out = []
    cur = ""
    for clause in clauses:
        if not cur:
            cur = clause
        elif len(cur) + 1 + len(clause) <= max_chars:
            cur = f"{cur} {clause}"
        else:
            out.extend(_split_long_sentence(cur, max_chars) if len(cur) > max_chars else [cur])
            cur = clause
    if cur:
        out.extend(_split_long_sentence(cur, max_chars) if len(cur) > max_chars else [cur])
    return out


def chunk_script(text: str, max_chars: int = 240, speaker: str = "") -> list[TextChunk]:
    """Split text on [pause Xms/s], paragraphs, and sentence boundaries."""
    cleaned = text.strip()
    if not cleaned:
        return []

    # First split by explicit [pause ...] tags while capturing requested pause ms
    parts = _PAUSE_RE.split(cleaned)
    # re.split with 2 capture groups returns: [text0, num1, unit1, text1, ...]
    segments: list[tuple[str, int]] = []
    idx = 0
    while idx < len(parts):
        seg_text = parts[idx].strip()
        explicit_pause = -1
        if idx + 2 < len(parts):
            val = float(parts[idx + 1])
            unit = (parts[idx + 2] or "ms").lower()
            explicit_pause = int(val * 1000) if unit == "s" else int(val)
        if seg_text:
            segments.append((seg_text, explicit_pause))
        idx += 3

    chunks: list[TextChunk] = []
    for s_idx, (seg, explicit_pause) in enumerate(segments):
        paragraphs = [re.sub(r"\s+", " ", p).strip() for p in re.split(r"\n\s*\n+", seg)]
        paragraphs = [p for p in paragraphs if p]
        for p_idx, para in enumerate(paragraphs):
            sentences = [s.strip() for s in _SENTENCE_SPLIT_RE.split(para) if s.strip()]
            units: list[str] = []
            for s in sentences:
                units.extend(_split_long_sentence(s, max_chars))

            packed: list[str] = []
            cur = ""
            for u in units:
                if not cur:
                    cur = u
                elif len(cur) + 1 + len(u) <= max_chars:
                    cur = f"{cur} {u}"
                else:
                    packed.append(cur)
                    cur = u
            if cur:
                packed.append(cur)

            is_last_seg = s_idx == len(segments) - 1
            is_last_para = p_idx == len(paragraphs) - 1
            for u_idx, piece in enumerate(packed):
                is_last_in_para = u_idx == len(packed) - 1
                if is_last_para and is_last_in_para:
                    pause_ms = explicit_pause if explicit_pause >= 0 else (0 if is_last_seg else 300)
                elif is_last_in_para:
                    pause_ms = 360
                else:
                    pause_ms = 160
                chunks.append(TextChunk(text=piece, pause_after_ms=pause_ms, speaker=speaker))

    return chunks


def parse_multispeaker_script(script: str) -> list[tuple[str, str]]:
    """Parse `[Speaker]: text` lines; unprefixed lines inherit the previous speaker or 'Default'."""
    turns: list[tuple[str, str]] = []
    current_speaker = "Default"
    for raw_line in script.splitlines():
        line = raw_line.strip()
        if not line:
            continue
        m = _SPEAKER_LINE_RE.match(line)
        if m:
            current_speaker = m.group(1).strip()
            content = m.group(2).strip()
        else:
            content = line
        if content:
            if turns and turns[-1][0] == current_speaker:
                turns[-1] = (current_speaker, turns[-1][1] + "\n\n" + content)
            else:
                turns.append((current_speaker, content))
    return turns
