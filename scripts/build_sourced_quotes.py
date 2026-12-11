"""Build the reviewed bilingual Sagius selection from frozen source records.

The English source rows and our Tamil renderings live in data/. No network
request is needed during an app or SQL seed build.
"""

from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ALLOWED_MOODS = {"sad", "focus", "calm", "anxious", "angry"}
ALLOWED_CATEGORIES = {"life", "career", "love"}


def build_sourced_quotes() -> list[dict]:
    source = json.loads(
        (ROOT / "data/raw/sagius_selected_en.json").read_text(encoding="utf-8")
    )
    translations = json.loads(
        (ROOT / "data/sagius_translations.json").read_text(encoding="utf-8")
    )
    by_id = {row["id"]: row for row in source}
    ids = [item[0] for item in translations]
    if len(source) != len(by_id) or len(ids) != len(set(ids)) or set(ids) != set(by_id):
        raise ValueError("Sagius source and Tamil translation IDs must match exactly")
    if len(ids) != 50:
        raise ValueError(f"Expected 50 curated Sagius quotes, got {len(ids)}")

    result = []
    for source_id, mood, category, tamil in translations:
        original = by_id[source_id]
        english = original["text"].strip()
        author = original["author"].strip()
        if mood not in ALLOWED_MOODS or category not in ALLOWED_CATEGORIES:
            raise ValueError(f"Invalid mood or category for Sagius {source_id}")
        if not tamil.strip() or not english or not author or "\ufffd" in english:
            raise ValueError(f"Incomplete or corrupted Sagius {source_id}")
        result.append(
            {
                "id": f"sagius-{source_id}",
                "quote_type": "english",
                "text_ta": tamil,
                "text_en": english,
                "author": author,
                "source_ref": f"{author} · Sagius",
                "category": category,
                "emotions": [mood],
                "is_pro": False,
                "is_published": True,
            }
        )
    if {mood: sum(mood in row["emotions"] for row in result) for mood in ALLOWED_MOODS} != {
        mood: 10 for mood in ALLOWED_MOODS
    }:
        raise ValueError("Expected ten sourced quotes for each feeling")
    return result


if __name__ == "__main__":
    print(f"Validated {len(build_sourced_quotes())} sourced bilingual quotes")
