"""Build the Avvaiyar, Bharathiyar and Naaladiyar rows from frozen sources.

The Tamil text is read from Project Madurai pages kept unchanged in
data/raw/project_madurai/ (their header page must stay with them). The English
meanings are Nex30's own, in data/tamil_works_english.txt.
"""

from __future__ import annotations

import html
import re
import unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw" / "project_madurai"
ENGLISH = ROOT / "data" / "tamil_works_english.txt"

# id prefix: (Tamil name, English name, author, verse count)
WORKS = {
    "aathichoodi": ("ஆத்திசூடி", "Aathichoodi", "Avvaiyar", 109),
    "konrai": ("கொன்றை வேந்தன்", "Konrai Vendhan", "Avvaiyar", 91),
    "moothurai": ("மூதுரை", "Moothurai", "Avvaiyar", 30),
    "nalvazhi": ("நல்வழி", "Nalvazhi", "Avvaiyar", 40),
    "naaladiyar": ("நாலடியார்", "Naaladiyar", "Jain monks", 400),
    "puthiya": ("புதிய ஆத்திசூடி", "Pudhiya Aathichoodi", "Subramania Bharati", 110),
    "pappa": ("பாப்பா பாட்டு", "Pappa Paattu", "Subramania Bharati", 16),
    "achamillai": ("அச்சமில்லை", "Achamillai", "Subramania Bharati", 2),
}

MOOD_TAGS = {"f": "focus", "c": "calm", "s": "sad", "x": "anxious", "a": "angry"}

# Slips in the typed source, corrected here and nowhere else.
CORRECTIONS = {
    ("konrai", 48): ("நல்லிணக்கம் அல்லல்", "நல்லிணக்கம் அல்லது அல்லல்"),
    ("konrai", 58): (" (? என்பது)", ""),
    ("moothurai", 13): ("நீட்டோ லை", "நீட்டோலை"),
    ("naaladiyar", 45): ("வேன3", "வேன்"),
}


def text_lines(page: str) -> list[str]:
    """The page as trimmed, non-blank lines of text."""
    raw = (RAW / page).read_text(encoding="utf-8-sig")
    raw = re.sub(r"(?i)<br\s*/?>|</(p|div|h\d|li|tr|center)>|<(p|h\d|li|hr)[^>]*>", "\n", raw)
    text = html.unescape(re.sub(r"<[^>]+>", "", raw)).replace("\xa0", " ")
    return [line for line in (" ".join(part.split()) for part in text.split("\n")) if line]


def between(lines: list[str], start: str, end: str) -> list[str]:
    """The lines after the one matching [start], up to the one matching [end]."""
    first = next(i for i, line in enumerate(lines) if re.match(start, line))
    last = next(i for i in range(first + 1, len(lines)) if re.match(end, lines[i]))
    return lines[first + 1 : last]


def numbered_lines(lines: list[str]) -> list[str]:
    found = [m.groups() for line in lines if (m := re.match(r"(\d+)\. (.+)", line))]
    if [int(number) for number, _ in found] != list(range(1, len(found) + 1)):
        raise ValueError("Source lines are not numbered in order")
    return [text for _, text in found]


def stanzas(lines: list[str], size: int | None = None) -> list[str]:
    """Verses that carry their number at the end of the last line. The source
    skips and repeats a number in places, so they are counted, not trusted."""
    verses, buffer = [], []
    for line in lines:
        end = re.match(r"(.*?)\s*(?<![\d.])(\d{1,3})$", line)
        buffer.append(end.group(1) if end else line)
        if end:
            # An invocation, which has no number, may precede the first verse.
            verses.append("\n".join(buffer[-size:] if size else buffer))
            buffer = []
    return verses


def naaladiyar(lines: list[str]) -> list[tuple[str, str]]:
    """Each verse with the Tamil name of its chapter."""
    verses: list[tuple[str, list[str]]] = []
    chapter = ""
    start = next(i for i, line in enumerate(lines) if line.startswith("1.1 "))
    for line in lines[start:]:
        if heading := re.match(r"\d\.\d{1,2}\.? (.+)", line):
            chapter = heading.group(1)
        elif re.match(r"\d\. \S*பால்", line) or re.match(r"\d\. காமநுதலியல்", line):
            continue
        elif re.match(r"This (page|file|webpage|unicode)|Please send", line):
            break
        elif verse := re.match(r"(\d{1,3})\.\s*(.+)", line):
            if int(verse.group(1)) != len(verses) + 1:
                raise ValueError(f"Naaladiyar verse {len(verses) + 1} is out of order")
            verses.append((chapter, [verse.group(2)]))
        elif verses and len(verses[-1][1]) < 4:
            verses[-1][1].append(line)
    return [(name, "\n".join(parts)) for name, parts in verses]


def repair(text: str) -> str:
    # The page's conversion from an older Tamil encoding left two letters broken.
    text = text.replace("ா஢", "ரி").replace("ு஡", "ூ")
    return re.sub(r"\s*\(;\)", ";", text)


def broken(text: str) -> bool:
    """True when a letter is not a real Tamil character."""
    return any(unicodedata.category(c) == "Cn" or c == "�" for c in text)


def english() -> dict[str, dict[int, tuple[str, str]]]:
    result: dict[str, dict[int, tuple[str, str]]] = {}
    section = ""
    for line in ENGLISH.read_text(encoding="utf-8").splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        if line.startswith("@"):
            section = line[1:].strip()
            result[section] = {}
            continue
        number, tags, meaning = line.split("|", 2)
        if int(number) in result[section] or set(tags) - set("fcsxawl!"):
            raise ValueError(f"Bad meaning line: {section} {number}")
        result[section][int(number)] = (tags, meaning.strip())
    return result


def sources() -> dict[str, list[str]]:
    avvaiyar = text_lines("pmuni0002.html")
    bharathi = text_lines("pmuni0021.html")
    aathi = between(avvaiyar, r"1\. ஆத்திசூடி$", r"2\. கொன்றை")
    konrai = between(avvaiyar, r"2\. கொன்றை", r"3\. ?மூதுரை")
    moothurai = between(avvaiyar, r"3\. ?மூதுரை", r"4\. ?நல்வழி")
    nalvazhi = between(avvaiyar, r"4\. ?நல்வழி", r"This page was first")
    puthiya = between(bharathi, r"நூல்$", r"2\. பாப்பாப் பாட்டு")
    pappa = between(bharathi, r"2\. பாப்பாப் பாட்டு", r"3\. முரசு")
    achamillai = between(bharathi, r"1\. அச்சமில்லை$", r"2\. ஐய பேரிகை")
    return {
        "aathichoodi": numbered_lines(aathi),
        "konrai": numbered_lines(konrai),
        "moothurai": stanzas(moothurai, size=4),
        "nalvazhi": stanzas(nalvazhi, size=4),
        # Every fifth line carries its line number.
        "puthiya": [re.sub(r"\s*\d+$", "", line) for line in puthiya],
        "pappa": stanzas(pappa, size=4),
        "achamillai": stanzas([line for line in achamillai if not line.startswith("(")]),
    }


def build_tamil_works() -> list[dict]:
    meanings = english()
    texts = sources()
    verses = naaladiyar(text_lines("pmuni0016.html"))
    chapter_names = meanings.pop("naaladiyar-chapters")
    result = []
    for prefix, (book_ta, book_en, author, count) in WORKS.items():
        lines = [text for _, text in verses] if prefix == "naaladiyar" else texts[prefix]
        if len(lines) != count:
            raise ValueError(f"{book_en}: expected {count} verses, got {len(lines)}")
        if prefix != "naaladiyar" and set(meanings[prefix]) != set(range(1, count + 1)):
            raise ValueError(f"{book_en}: every verse needs one English meaning")
        for number, text in enumerate(lines, 1):
            if (prefix, number) in CORRECTIONS:
                wrong, right = CORRECTIONS[prefix, number]
                if wrong not in text:
                    raise ValueError(f"{book_en} {number}: correction no longer applies")
                text = text.replace(wrong, right)
            text = repair(text)
            if broken(text):
                # Better absent than guessed at.
                print(f"Left out {book_en} {number}: unreadable letters in the source")
                continue
            chapter = (number - 1) // 10 + 1 if prefix == "naaladiyar" else None
            tags, meaning = (
                (chapter_names[chapter][0], "") if chapter else meanings[prefix][number]
            )
            chapter_ta = verses[number - 1][0] if chapter else ""
            if chapter and chapter_ta != verses[(chapter - 1) * 10][0]:
                raise ValueError(f"Naaladiyar {number} is not in chapter {chapter}")
            result.append(
                {
                    "id": f"{prefix}-{number:03d}",
                    "quote_type": "tamil_literature",
                    "text_ta": text,
                    "text_en": meaning,
                    "author": author,
                    "source_ref": f"{book_en} {number} · Project Madurai",
                    "category": "career" if "w" in tags else "love" if "l" in tags else "life",
                    "book_ta": book_ta,
                    "book_en": book_en,
                    "chapter_ta": chapter_ta,
                    "chapter_en": chapter_names[chapter][1] if chapter else "",
                    "chapter_number": chapter,
                    "emotions": [MOOD_TAGS[tag] for tag in tags if tag in MOOD_TAGS],
                    "is_widget_friendly": "!" not in tags
                    and len(text) <= 110
                    and len(meaning) <= 180,
                    "is_pro": False,
                }
            )
    return result


if __name__ == "__main__":
    rows = build_tamil_works()
    for prefix, (_, book_en, _, _) in WORKS.items():
        print(book_en, sum(row["id"].startswith(prefix + "-") for row in rows))
