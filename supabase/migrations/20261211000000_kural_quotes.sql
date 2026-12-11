-- Nex30 Kural & Quotes. Create the new schema before the following migration
-- retires the old resolution tables. Existing auth users and profiles remain.

alter table public.profiles
  add column if not exists full_name text
    check (full_name is null or char_length(full_name) between 1 and 100);

create table public.quotes (
  id                 text primary key check (char_length(id) between 1 and 80),
  kural_number       integer unique check (kural_number between 1 and 1330),
  quote_type         text not null check (quote_type in
                       ('thirukkural', 'tamil_literature', 'tamil_proverb', 'english')),
  text_ta            text not null default '',
  text_en            text not null default '',
  transliteration    text not null default '',
  author             text not null default '',
  source_ref         text not null default '',
  category           text not null check (category in ('career', 'love', 'life')),
  book_ta            text not null default '',
  book_en            text not null default '',
  chapter_ta         text not null default '',
  chapter_en         text not null default '',
  chapter_number     integer check (chapter_number between 1 and 133),
  emotions           text[] not null default '{}',
  is_widget_friendly boolean not null default false,
  is_pro             boolean not null default false,
  is_published       boolean not null default true,
  created_at         timestamptz not null default now(),
  updated_at         timestamptz not null default now(),
  check (text_ta <> '' or text_en <> ''),
  check (cardinality(emotions) <= 6)
);
create index quotes_category_idx on public.quotes (category, kural_number);
create index quotes_emotions_idx on public.quotes using gin (emotions);
create index quotes_updated_idx on public.quotes (updated_at);

create table public.user_favorites (
  user_id     uuid not null references public.profiles (id) on delete cascade,
  quote_id    text not null references public.quotes (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (user_id, quote_id)
);

create table public.user_collections (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles (id) on delete cascade,
  name        text not null check (char_length(name) between 1 and 50),
  mood        text check (mood in ('sad', 'focus', 'calm', 'anxious', 'angry')),
  created_at  timestamptz not null default now(),
  unique (id, user_id)
);
create index user_collections_user_idx on public.user_collections (user_id);

create table public.collection_quotes (
  collection_id uuid not null,
  user_id       uuid not null,
  quote_id      text not null references public.quotes (id) on delete cascade,
  added_at      timestamptz not null default now(),
  primary key (collection_id, quote_id),
  foreign key (collection_id, user_id)
    references public.user_collections (id, user_id) on delete cascade
);

create table public.widget_preferences (
  user_id      uuid primary key references public.profiles (id) on delete cascade,
  language     text not null default 'bilingual'
                 check (language in ('tamil', 'english', 'bilingual')),
  theme        text not null default 'glass_dark'
                 check (theme in ('glass_dark', 'midnight', 'teal')),
  tamil_font   text not null default 'noto_sans'
                 check (tamil_font in ('noto_sans', 'baloo', 'kavivanar')),
  refresh_rate text not null default 'daily'
                 check (refresh_rate in ('hourly', 'three_hour', 'daily')),
  mood         text not null default 'daily'
                 check (mood in ('daily', 'sad', 'focus', 'calm')),
  updated_at   timestamptz not null default now()
);

create table public.app_config (
  id             boolean primary key default true check (id),
  quotes_version integer not null default 1 check (quotes_version > 0),
  force_sync     boolean not null default false,
  updated_at     timestamptz not null default now()
);
insert into public.app_config (id) values (true);

-- Only service-role Edge Functions can read or change OTPs. Hashes are HMAC
-- SHA-256 digests using a separate secret, so a database leak cannot cheaply
-- brute-force a six-digit code.
create table public.email_otps (
  email             text primary key check (email = lower(trim(email))),
  otp_hash          text not null check (char_length(otp_hash) = 64),
  expires_at        timestamptz not null,
  attempts          integer not null default 0 check (attempts between 0 and 5),
  window_started_at timestamptz not null default now(),
  sent_count        integer not null default 1 check (sent_count between 1 and 3),
  updated_at        timestamptz not null default now()
);

alter table public.quotes enable row level security;
alter table public.user_favorites enable row level security;
alter table public.user_collections enable row level security;
alter table public.collection_quotes enable row level security;
alter table public.widget_preferences enable row level security;
alter table public.app_config enable row level security;
alter table public.email_otps enable row level security;

-- RLS can call this narrow helper without granting clients the older
-- is_pro_user(uuid) function, which accepts arbitrary account IDs.
create function public.current_user_is_pro() returns boolean
language sql stable security definer set search_path = public as $$
  select public.is_pro_user((select auth.uid()))
$$;
revoke all on function public.current_user_is_pro() from public, anon;
grant execute on function public.current_user_is_pro() to authenticated;

revoke all on public.quotes, public.user_favorites, public.user_collections,
  public.collection_quotes, public.widget_preferences, public.app_config,
  public.email_otps from anon, authenticated;
grant all on public.quotes, public.user_favorites, public.user_collections,
  public.collection_quotes, public.widget_preferences, public.app_config,
  public.email_otps to service_role;

grant select on public.quotes, public.app_config to anon, authenticated;
grant select, insert, delete on public.user_favorites to authenticated;
grant select, insert, update, delete on public.user_collections,
  public.collection_quotes, public.widget_preferences to authenticated;

create policy "free published quotes" on public.quotes
  for select to anon
  using (is_published and not is_pro);
create policy "visible published quotes" on public.quotes
  for select to authenticated
  using (is_published and
    (not is_pro or (select public.current_user_is_pro())));
create policy "read quote version" on public.app_config
  for select to anon, authenticated using (true);

create policy "own favorites" on public.user_favorites
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy "own collections" on public.user_collections
  for all to authenticated
  using (user_id = (select auth.uid()) and (select public.current_user_is_pro()))
  with check (user_id = (select auth.uid()) and (select public.current_user_is_pro()));
create policy "own collection quotes" on public.collection_quotes
  for all to authenticated
  using (user_id = (select auth.uid()) and (select public.current_user_is_pro()))
  with check (user_id = (select auth.uid()) and (select public.current_user_is_pro()));
create policy "own widget settings" on public.widget_preferences
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()) and
    ((select public.current_user_is_pro()) or
     (theme = 'glass_dark' and tamil_font = 'noto_sans'
      and refresh_rate = 'daily' and mood = 'daily')));

create function public.issue_email_otp(p_email text, p_hash text)
returns boolean language plpgsql security definer set search_path = public as $$
declare current_row public.email_otps%rowtype;
begin
  p_email := lower(trim(p_email));
  perform pg_advisory_xact_lock(hashtext(p_email));
  select * into current_row from public.email_otps where email = p_email for update;
  if found and current_row.window_started_at > now() - interval '15 minutes'
    and current_row.sent_count >= 3 then
    return false;
  end if;
  insert into public.email_otps
    (email, otp_hash, expires_at, attempts, window_started_at, sent_count, updated_at)
  values (p_email, p_hash, now() + interval '5 minutes', 0,
    case when found and current_row.window_started_at > now() - interval '15 minutes'
      then current_row.window_started_at else now() end,
    case when found and current_row.window_started_at > now() - interval '15 minutes'
      then current_row.sent_count + 1 else 1 end,
    now())
  on conflict (email) do update set
    otp_hash = excluded.otp_hash, expires_at = excluded.expires_at,
    attempts = 0, window_started_at = excluded.window_started_at,
    sent_count = excluded.sent_count, updated_at = now();
  return true;
end $$;

create function public.consume_email_otp(p_email text, p_hash text)
returns boolean language plpgsql security definer set search_path = public as $$
declare current_row public.email_otps%rowtype;
begin
  p_email := lower(trim(p_email));
  select * into current_row from public.email_otps where email = p_email for update;
  if not found or current_row.expires_at <= now() or current_row.attempts >= 5 then
    return false;
  end if;
  if current_row.otp_hash = p_hash then
    delete from public.email_otps where email = p_email;
    return true;
  end if;
  update public.email_otps set attempts = attempts + 1, updated_at = now()
    where email = p_email;
  return false;
end $$;

revoke all on function public.issue_email_otp(text, text) from public, anon, authenticated;
revoke all on function public.consume_email_otp(text, text) from public, anon, authenticated;
grant execute on function public.issue_email_otp(text, text) to service_role;
grant execute on function public.consume_email_otp(text, text) to service_role;
