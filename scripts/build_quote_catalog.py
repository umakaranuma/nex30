"""Build the offline catalog from the attributed Thirukkural source dataset.

Run: python scripts/build_quote_catalog.py
Only the ancient Tamil verses and the source's English verse couplets are
copied. Modern commentaries in the source are deliberately excluded. Original
free Nex30 quotes are appended for offline use; Pro quotes stay server-side.
"""

from __future__ import annotations

import json
import re
import shutil
import unicodedata
from pathlib import Path

from build_sourced_quotes import build_sourced_quotes
from build_tamil_works import build_tamil_works

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"
OUT = ROOT / "assets" / "data"

MOOD_CHAPTERS = {
    "sad": {8, 10, 11, 16, 25, 63, 79, 81},
    "focus": {40, 42, 43, 47, 49, 54, 60, 61, 62, 67, 68},
    "calm": {13, 16, 25, 30, 31, 35, 37},
    "anxious": {16, 25, 47, 49, 51, 63},
    "angry": {13, 16, 31, 32, 33},
}


def clean(value: str) -> str:
    return unicodedata.normalize("NFC", " ".join(value.split())).strip()


# The source lost the line break in many couplets ("to feedWith"). These are the
# places where the first line ends by closing a quotation, so the space follows
# the quote mark. Everywhere else it goes before the second line.
CLOSING_QUOTE = {69, 516, 661, 662, 976, 1316}
LINE_BREAK = re.compile(
    r"""
      (?<=[^\s(\-])(?=['"][A-Z])    # lore.'Tis   an opening quote
    | (?<=[a-z])(?=[A-Z(])          # feedWith
    | (?<=\bI)(?=[A-Z][a-z])         # ISee
    | (?<=[,;:.?!])(?=[A-Z(])       # done?To
    | (?<=-)(?=['"]?[A-Z])          # due,'-They
    """,
    re.VERBOSE,
)


def unjoin(couplet: str, number: int) -> str:
    """Puts the space back between the two lines of an English couplet."""
    if number in CLOSING_QUOTE:
        return re.sub(r"""(?<=\S['"])(?=[A-Z])""", " ", couplet)
    return LINE_BREAK.sub(" ", couplet)


def chapters() -> dict[int, dict]:
    data = json.loads((RAW / "detail.json").read_text(encoding="utf-8"))[0]
    result = {}
    for book in data["section"]["detail"]:
        for group in book["chapterGroup"]["detail"]:
            for chapter in group["chapters"]["detail"]:
                for number in range(chapter["start"], chapter["end"] + 1):
                    result[number] = {
                        "book_ta": clean(book["name"]),
                        "book_en": clean(book["translation"]),
                        "chapter_ta": clean(chapter["name"]),
                        "chapter_en": clean(chapter["translation"]),
                        "chapter_number": chapter["number"],
                    }
    if len(result) != 1330:
        raise ValueError(f"Expected 1,330 chapter mappings; got {len(result)}")
    return result


def build() -> list[dict]:
    source = json.loads((RAW / "thirukkural.json").read_text(encoding="utf-8"))[
        "kural"
    ]
    by_number = chapters()
    if sorted(row["Number"] for row in source) != list(range(1, 1331)):
        raise ValueError("Kural numbers must be unique and contiguous from 1 to 1330")

    quotes = []
    for row in source:
        number = row["Number"]
        chapter = by_number[number]
        tamil = clean(row["Line1"]) + "\n" + clean(row["Line2"])
        english = clean(unjoin(row["couplet"], number))
        if not tamil.strip() or not english:
            raise ValueError(f"Missing verse text for Kural {number}")
        chapter_number = chapter["chapter_number"]
        category = (
            "love"
            if chapter_number >= 109
            else "career"
            if 39 <= chapter_number <= 78
            else "life"
        )
        quotes.append(
            {
                "id": f"kural-{number:04d}",
                "kural_number": number,
                "quote_type": "thirukkural",
                "text_ta": tamil,
                "text_en": english,
                "transliteration": clean(row["transliteration1"])
                + " / "
                + clean(row["transliteration2"]),
                "author": "Thiruvalluvar",
                "source_ref": f"Thirukkural {number}",
                "category": category,
                "emotions": [
                    mood
                    for mood, chapter_numbers in MOOD_CHAPTERS.items()
                    if chapter_number in chapter_numbers
                ],
                "is_widget_friendly": len(tamil) <= 110 and len(english) <= 180,
                "is_pro": False,
                **chapter,
            }
        )
    editorial = json.loads((ROOT / "data" / "editorial_quotes.json").read_text(encoding="utf-8"))
    for quote in editorial:
        if quote["is_pro"]:
            continue
        quotes.append({
            **quote,
            "is_widget_friendly": len(quote["text_ta"]) <= 110
            and len(quote["text_en"]) <= 180,
        })
    for quote in build_sourced_quotes():
        quotes.append({
            **quote,
            "is_widget_friendly": len(quote["text_ta"]) <= 110
            and len(quote["text_en"]) <= 180,
        })
    quotes.extend(build_tamil_works())
    if len({quote["id"] for quote in quotes}) != len(quotes):
        raise ValueError("Duplicate ids across Kurals and other quotes")
    return quotes


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    quotes = build()
    (OUT / "quotes.json").write_text(
        json.dumps(quotes, ensure_ascii=False, separators=(",", ":")) + "\n",
        encoding="utf-8",
    )
    shutil.copyfile(RAW / "LICENSE", OUT / "THIRUKKURAL_LICENSE.txt")
    print(f"Wrote 1330 Kurals and {len(quotes) - 1330} free quotes to {OUT / 'quotes.json'}")
