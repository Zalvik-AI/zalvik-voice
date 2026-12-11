"""Offline 200-language translation powered by local NLLB-200 distilled 600M."""
from __future__ import annotations

import gc
import os
import time
from typing import Optional

from model_discovery import discover_translation_models

NLLB_LANG_CODES = {
    "English": "eng_Latn",
    "Hindi": "hin_Deva",
    "Hinglish": "hin_Deva",
    "Spanish": "spa_Latn",
    "French": "fra_Latn",
    "German": "deu_Latn",
    "Japanese": "jpn_Jpan",
    "Chinese": "zho_Hans",
    "Korean": "kor_Hang",
    "Portuguese": "por_Latn",
    "Italian": "ita_Latn",
    "Arabic": "arb_Arab",
    "Russian": "rus_Cyrl",
    "en": "eng_Latn",
    "hi": "hin_Deva",
    "hinglish": "hin_Deva",
    "es": "spa_Latn",
    "fr": "fra_Latn",
    "de": "deu_Latn",
    "ja": "jpn_Jpan",
    "zh": "zho_Hans",
    "ko": "kor_Hang",
    "pt": "por_Latn",
    "it": "ita_Latn",
    "ar": "arb_Arab",
    "ru": "rus_Cyrl",
}


def resolve_nllb_code(lang: str) -> str:
    return NLLB_LANG_CODES.get(lang) or NLLB_LANG_CODES.get(lang.strip(), "eng_Latn")


def translate_text(
    text: str,
    src_lang: str = "English",
    tgt_lang: str = "Hindi",
) -> dict:
    """Translate text locally via cached NLLB-200 and unload model cleanly."""
    cleaned = text.strip()
    if not cleaned:
        raise ValueError("Source text for translation is empty.")

    models = [m for m in discover_translation_models() if m.ready]
    if not models or not models[0].snapshot_path:
        raise RuntimeError(
            "Offline translation model (facebook/nllb-200-distilled-600M) is not installed locally. "
            "Install it in Model Manager to enable offline translation & video dubbing."
        )

    os.environ["HF_HUB_OFFLINE"] = "1"
    os.environ["TRANSFORMERS_OFFLINE"] = "1"
    from transformers import AutoModelForSeq2SeqLM, AutoTokenizer

    src_code = resolve_nllb_code(src_lang)
    tgt_code = resolve_nllb_code(tgt_lang)
    if src_code == tgt_code:
        return {"translated_text": cleaned, "src_code": src_code, "tgt_code": tgt_code, "elapsed_s": 0.0}

    t0 = time.perf_counter()
    snap = models[0].snapshot_path
    tok = AutoTokenizer.from_pretrained(snap, local_files_only=True, src_lang=src_code)
    mdl = AutoModelForSeq2SeqLM.from_pretrained(snap, local_files_only=True)
    try:
        # Translate sentence-by-sentence / paragraph-by-paragraph to avoid clipping
        paragraphs = [p.strip() for p in cleaned.split("\n") if p.strip()]
        out_paras: list[str] = []
        forced_bos = tok.convert_tokens_to_ids(tgt_code)
        for p in paragraphs:
            inp = tok(p, return_tensors="pt", truncation=True, max_length=512)
            gen = mdl.generate(**inp, forced_bos_token_id=forced_bos, max_new_tokens=512)
            out_paras.append(tok.batch_decode(gen, skip_special_tokens=True)[0].strip())
        translated = "\n".join(out_paras)
    finally:
        del mdl, tok
        gc.collect()

    return {
        "translated_text": translated,
        "src_code": src_code,
        "tgt_code": tgt_code,
        "elapsed_s": round(time.perf_counter() - t0, 3),
    }


if __name__ == "__main__":
    import argparse
    import json

    parser = argparse.ArgumentParser()
    parser.add_argument("--text", required=True)
    parser.add_argument("--src", default="English")
    parser.add_argument("--tgt", default="Hindi")
    args = parser.parse_args()
    print(json.dumps(translate_text(args.text, args.src, args.tgt), ensure_ascii=False))
