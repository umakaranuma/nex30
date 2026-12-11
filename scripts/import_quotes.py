"""Validate and upsert quote JSON into the linked Supabase project.

Environment: SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY (or SUPABASE_SECRET_KEY).
Run `python scripts/import_quotes.py --validate-only` before a remote import.
Additional curated datasets can use the same normalized JSON shape as
assets/data/quotes.json. Keep each source's licence with the raw file.
"""

from __future__ import annotations

import argparse
import json
import os
import urllib.error
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REQUIRED = {"id", "quote_type", "text_ta", "text_en", "author", "source_ref", "category"}
TYPES = {"thirukkural", "tamil_literature", "tamil_proverb", "english"}
CATEGORIES = {"career", "love", "life"}
MOODS = {"sad", "focus", "calm", "anxious", "angry"}


def validate(path: Path) -> list[dict]:
    rows = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(rows, list):
        raise ValueError("Input must be a JSON array")
    ids = set()
    clean = []
    for index, row in enumerate(rows, 1):
        if not isinstance(row, dict) or REQUIRED - row.keys():
            raise ValueError(f"Row {index} is missing required fields")
        if not row["id"] or row["id"] in ids:
            raise ValueError(f"Duplicate or blank quote id at row {index}")
        ids.add(row["id"])
        if row["quote_type"] not in TYPES or row["category"] not in CATEGORIES:
            raise ValueError(f"Invalid quote type or category at row {index}")
        if not row["text_ta"] and not row["text_en"]:
            raise ValueError(f"No text at row {index}")
        if not row["source_ref"] or not row["author"]:
            raise ValueError(f"Missing source attribution at row {index}")
        if set(row.get("emotions", [])) - MOODS:
            raise ValueError(f"Unknown mood at row {index}")
        entry = dict(row)
        # A row may opt out of widgets and the lock screen, whatever its length.
        entry["is_widget_friendly"] = bool(row.get("is_widget_friendly", True)) and (
            len(entry["text_ta"]) <= 110 and len(entry["text_en"]) <= 180
        )
        entry["is_published"] = bool(entry.get("is_published", True))
        clean.append(entry)
    return clean


def request(url: str, key: str, method: str, data: object | None = None) -> object:
    headers = {"apikey": key, "Authorization": f"Bearer {key}"}
    if data is not None:
        headers.update({
            "Content-Type": "application/json",
            "Prefer": "resolution=merge-duplicates,return=minimal",
        })
    payload = None if data is None else json.dumps(data, ensure_ascii=False).encode()
    req = urllib.request.Request(url, payload, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=45) as response:
            body = response.read()
            return json.loads(body) if body else None
    except urllib.error.HTTPError as error:
        raise RuntimeError(f"Supabase returned HTTP {error.code}: {error.read()[:500]!r}") from error


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", type=Path, default=ROOT / "assets/data/quotes.json")
    parser.add_argument("--validate-only", action="store_true")
    args = parser.parse_args()
    rows = validate(args.input)
    print(f"Validated {len(rows)} unique quotes")
    if args.validate_only:
        return
    url = os.environ.get("SUPABASE_URL", "").rstrip("/")
    key = os.environ.get("SUPABASE_SECRET_KEY") or os.environ.get(
        "SUPABASE_SERVICE_ROLE_KEY", ""
    )
    if not url or not key:
        raise SystemExit("SUPABASE_URL and a service key are required")
    base = f"{url}/rest/v1"
    for start in range(0, len(rows), 100):
        batch = rows[start : start + 100]
        request(f"{base}/quotes?on_conflict=id", key, "POST", batch)
        print(f"Imported {min(start + 100, len(rows))}/{len(rows)}")
    config = request(f"{base}/app_config?select=quotes_version&id=eq.true", key, "GET")
    version = config[0]["quotes_version"] if config else 0
    request(
        f"{base}/app_config?id=eq.true", key, "PATCH",
        {"quotes_version": version + 1, "force_sync": False},
    )
    print(f"Catalog version is now {version + 1}")


if __name__ == "__main__":
    main()
