"""Generate paste-ready, repeatable Supabase SQL Editor seeds.

Run: python scripts/build_sql_editor_seed.py
Outputs SQL Editor-sized numbered files under supabase/seeds/.
No database credentials are needed to generate these files.
"""

from __future__ import annotations

import json
from pathlib import Path

from import_quotes import validate
from build_sourced_quotes import build_sourced_quotes
from build_tamil_works import build_tamil_works

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "supabase" / "seeds"
CHUNK_SIZE = 100

COLUMNS = (
    "kural_number", "quote_type", "text_ta", "text_en", "transliteration",
    "author", "source_ref", "category", "book_ta", "book_en",
    "chapter_ta", "chapter_en", "chapter_number", "emotions",
    "is_widget_friendly", "is_pro", "is_published",
)


def catalog() -> list[dict]:
    bundled = validate(ROOT / "assets" / "data" / "quotes.json")
    editorial = validate(ROOT / "data" / "editorial_quotes.json")
    kurals = [row for row in bundled if row["quote_type"] == "thirukkural"]
    if len(kurals) != 1330 or {row["kural_number"] for row in kurals} != set(range(1, 1331)):
        raise ValueError("The bundled Thirukkural must contain numbers 1–1330 exactly once")
    if len(editorial) != 20 or sum(not row["is_pro"] for row in editorial) != 10:
        raise ValueError("Expected 10 free and 10 Pro Nex30 Originals")
    # Without the flag the database stores false, and a sync would then take
    # these off every widget.
    sourced = [
        {**row, "is_widget_friendly": len(row["text_ta"]) <= 110 and len(row["text_en"]) <= 180}
        for row in build_sourced_quotes()
    ]
    rows = kurals + editorial + sourced + build_tamil_works()
    if len({row["id"] for row in rows}) != len(rows):
        raise ValueError("Quote IDs must be unique")
    return rows


def insert_sql(rows: list[dict]) -> str:
    payload = json.dumps(rows, ensure_ascii=False, separators=(",", ":"))
    if "$nex30_seed$" in payload:
        raise ValueError("SQL dollar quote delimiter appears in source content")
    updates = ",\n  ".join(f"{column} = excluded.{column}" for column in COLUMNS)
    return f"""insert into public.quotes (
  id, {', '.join(COLUMNS)}, updated_at
)
select
  item->>'id',
  nullif(item->>'kural_number', '')::integer,
  item->>'quote_type',
  coalesce(item->>'text_ta', ''),
  coalesce(item->>'text_en', ''),
  coalesce(item->>'transliteration', ''),
  item->>'author',
  item->>'source_ref',
  item->>'category',
  coalesce(item->>'book_ta', ''),
  coalesce(item->>'book_en', ''),
  coalesce(item->>'chapter_ta', ''),
  coalesce(item->>'chapter_en', ''),
  nullif(item->>'chapter_number', '')::integer,
  array(select jsonb_array_elements_text(coalesce(item->'emotions', '[]'::jsonb))),
  coalesce((item->>'is_widget_friendly')::boolean, false),
  coalesce((item->>'is_pro')::boolean, false),
  coalesce((item->>'is_published')::boolean, true),
  now()
from jsonb_array_elements($nex30_seed${payload}$nex30_seed$::jsonb) as input(item)
where true
on conflict (id) do update set
  {updates},
  updated_at = now();
"""


FINALIZE = """do $verify_seed$
begin
  if (select count(*) from public.quotes where quote_type = 'thirukkural') <> 1330
     or (select count(*) from public.quotes where id like 'nex30-%' and not is_pro) <> 10
     or (select count(*) from public.quotes where id like 'nex30-%' and is_pro) <> 10
     or (select count(*) from public.quotes where id like 'sagius-%') <> 50
     or (select count(*) from public.quotes where source_ref like '%Project Madurai') <> {works} then
    raise exception 'Incomplete Nex30 seed. Run every numbered seed file first.';
  end if;
end $verify_seed$;

update public.app_config
set quotes_version = quotes_version + 1,
    force_sync = false,
    updated_at = now()
where id = true;
"""

COUNTS = """select
  count(*) filter (where quote_type = 'thirukkural') as thirukkural,
  count(*) filter (where id like 'nex30-%' and not is_pro) as free_originals,
  count(*) filter (where id like 'nex30-%' and is_pro) as pro_originals,
  count(*) filter (where id like 'sagius-%') as sourced_quotes,
  count(*) filter (where source_ref like '%Project Madurai') as tamil_works,
  (select quotes_version from public.app_config where id = true) as quotes_version
from public.quotes;
"""


def main() -> None:
    rows = catalog()
    works = sum(row["source_ref"].endswith("Project Madurai") for row in rows)
    finalize = FINALIZE.replace("{works}", str(works))
    OUT.mkdir(parents=True, exist_ok=True)
    chunks = [rows[start : start + CHUNK_SIZE] for start in range(0, len(rows), CHUNK_SIZE)]
    header = "-- Nex30 SQL Editor seed. Run as project owner, after both migrations. UTF-8.\n"
    for number, chunk in enumerate(chunks, 1):
        (OUT / f"{number:02d}_quotes.sql").write_text(
            header + f"-- Batch {number}/{len(chunks)}; {len(chunk)} quotes. Safe to rerun.\n"
            + "begin;\n" + insert_sql(chunk) + "commit;\n",
            encoding="utf-8",
        )
    (OUT / "99_finalize.sql").write_text(
        header + "-- Run after every numbered batch. Run once for a version bump.\n"
        + "begin;\n" + finalize + "commit;\n" + COUNTS,
        encoding="utf-8",
    )
    (OUT / "seed_all.sql").write_text(
        header + "-- TOO LARGE FOR THE SUPABASE SQL EDITOR. Use the numbered batches instead.\n"
        + "-- This combined file is only for a direct database connection such as psql.\n"
        + "begin;\n" + "\n".join(insert_sql(chunk) for chunk in chunks)
        + finalize + "commit;\n" + COUNTS,
        encoding="utf-8",
    )
    # A smaller catalog or larger batches would leave old files behind.
    for stale in OUT.glob("*_quotes.sql"):
        if int(stale.name.split("_")[0]) > len(chunks):
            stale.unlink()
    sizes = [(OUT / f"{number:02d}_quotes.sql").stat().st_size for number in range(1, len(chunks) + 1)]
    print(f"Generated {len(rows)} quotes in {len(chunks)} SQL Editor batches ({max(sizes):,} bytes max)")


if __name__ == "__main__":
    main()
