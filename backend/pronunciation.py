"""Custom pronunciation dictionary & text normalization."""
from __future__ import annotations

import re
from typing import Iterable


def apply_pronunciation_rules(text: str, rules: Iterable[dict]) -> str:
    """Apply user-defined term -> phonetic replacement rules with word boundaries."""
    result = text
    for rule in rules:
        term = str(rule.get("term", "")).strip()
        replacement = str(rule.get("replacement", "")).strip()
        if not term or not replacement:
            continue
        case_sensitive = bool(rule.get("case_sensitive", False))
        flags = 0 if case_sensitive else re.IGNORECASE
        pattern = re.compile(rf"(?<!\w){re.escape(term)}(?!\w)", flags)
        result = pattern.sub(lambda _m: replacement, result)
    return result
