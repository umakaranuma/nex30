-- Nex30 schema, row-level security and server-enforced limits.
--
-- Rule of thumb: anything that costs money or unlocks Pro is written only by
-- security-definer functions or the service role, never directly by clients.

-- ---------------------------------------------------------------- tables ----

create table public.profiles (
  id              uuid primary key references auth.users (id) on delete cascade,
  email           text,
  is_pro          boolean not null default false,
  pro_expires_at  timestamptz,
  ai_trial_used   int not null default 0,
  ai_month        text,
  ai_month_count  int not null default 0,
  ai_day          date,
  ai_day_count    int not null default 0,
  rc_event_at     timestamptz,
  created_at      timestamptz not null default now()
);

create table public.goals (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references public.profiles (id) on delete cascade,
  title         text not null check (char_length(title) between 1 and 80),
  kind          text not null check (kind in ('routine', 'target', 'project')),
  area          text not null default 'other' check (char_length(area) <= 20),
  status        text not null default 'active'
                check (status in ('active', 'paused', 'done', 'later')),
  start_date    date not null,
  deadline      date,
  target_amount numeric check (target_amount > 0),
  unit          text not null default '' check (char_length(unit) <= 20),
  resolution    text not null default '' check (char_length(resolution) <= 40),
  outcome       text not null default '' check (char_length(outcome) <= 200),
  measure       text not null default 'none' check (char_length(measure) <= 20),
  baseline      numeric check (baseline >= 0),
  limit_value   numeric check (limit_value >= 0),
  answers       jsonb not null default '{}'
                check (pg_column_size(answers) <= 4000),
  milestones    jsonb not null default '[]'
                check (pg_column_size(milestones) <= 8000),
  created_at    timestamptz not null default now(),
  unique (id, user_id)
);

create table public.actions (
  id             uuid primary key default gen_random_uuid(),
  goal_id        uuid not null,
  user_id        uuid not null,
  title          text not null check (char_length(title) between 1 and 80),
  tracking_type  text not null
                 check (tracking_type in ('yes_no', 'target_number', 'duration', 'sub_tasks')),
  daily_target   numeric not null default 1 check (daily_target > 0),
  unit           text not null default '' check (char_length(unit) <= 20),
  sub_tasks      jsonb not null default '[]',
  minutes        int check (minutes > 0),
  small_title    text check (char_length(small_title) <= 80),
  small_minutes  int check (small_minutes > 0),
  weekdays       jsonb not null default '[]',
  per_week       int not null default 7 check (per_week between 1 and 7),
  reminder_time  time,
  monthly        boolean not null default false,
  position       int not null default 0,
  scheduled_from date not null,
  -- The composite key means an action can only hang off its owner's goal.
  foreign key (goal_id, user_id) references public.goals (id, user_id) on delete cascade,
  unique (id, user_id)
);

create table public.daily_logs (
  id                  uuid primary key default gen_random_uuid(),
  action_id           uuid not null,
  user_id             uuid not null,
  log_date            date not null,
  logged_value        numeric not null default 0 check (logged_value >= 0),
  completed_sub_tasks jsonb not null default '[]',
  status              text not null default 'open'
                      check (status in ('open', 'done', 'small', 'skipped', 'moved')),
  moved_to            date,
  note                text check (char_length(note) <= 200),
  foreign key (action_id, user_id) references public.actions (id, user_id) on delete cascade,
  unique (action_id, log_date)
);

-- How things are, separately from what was done: hours, money, or a 1-5 answer.
create table public.measurements (
  id        uuid primary key default gen_random_uuid(),
  goal_id   uuid not null,
  user_id   uuid not null,
  log_date  date not null,
  value     numeric not null check (value >= 0),
  foreign key (goal_id, user_id) references public.goals (id, user_id) on delete cascade,
  unique (goal_id, log_date)
);

-- Server-wide spending control. A per-user cap alone does not cap the bill:
-- change the number with
--   update public.app_limits set monthly_ai_calls = 5000;
create table public.app_limits (
  id               boolean primary key default true check (id),
  monthly_ai_calls int not null default 20000 check (monthly_ai_calls >= 0)
);
insert into public.app_limits default values;

create table public.ai_usage (
  month text primary key,
  calls int not null default 0
);

create index goals_user_idx on public.goals (user_id);
create index actions_user_idx on public.actions (user_id);
create index actions_goal_idx on public.actions (goal_id);
create index daily_logs_user_idx on public.daily_logs (user_id);
create index measurements_user_idx on public.measurements (user_id);

-- ------------------------------------------------------------ privileges ----

alter table public.profiles   enable row level security;
alter table public.goals      enable row level security;
alter table public.actions    enable row level security;
alter table public.daily_logs enable row level security;
alter table public.measurements enable row level security;
alter table public.app_limits enable row level security;
alter table public.ai_usage   enable row level security;

revoke all on public.profiles, public.goals, public.actions, public.daily_logs,
  public.measurements, public.app_limits, public.ai_usage
  from anon, authenticated;
grant all on public.profiles, public.goals, public.actions, public.daily_logs,
  public.measurements, public.app_limits, public.ai_usage
  to service_role;

-- Read-only: otherwise a user could set is_pro = true on their own row.
grant select on public.profiles to authenticated;
grant select, insert, update, delete
  on public.goals, public.actions, public.daily_logs, public.measurements
  to authenticated;

create policy "read own profile" on public.profiles
  for select to authenticated using (id = (select auth.uid()));

create policy "own goals" on public.goals
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy "own actions" on public.actions
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy "own logs" on public.daily_logs
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

create policy "own measurements" on public.measurements
  for all to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

-- ------------------------------------------------------------- functions ----

create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, email) values (new.id, new.email)
  on conflict (id) do nothing;
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- Accounts created before this migration ran would otherwise have no profile.
insert into public.profiles (id, email)
select id, email from auth.users
on conflict (id) do nothing;

create function public.is_pro_user(p_user uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select coalesce(
    (select is_pro and (pro_expires_at is null or pro_expires_at > now())
       from profiles where id = p_user),
    false)
$$;

-- Free plan: three active goals. Paused and finished goals do not count.
create function public.enforce_goal_limit() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status <> 'active' then
    return new;
  end if;
  -- Also fires for upserts of an existing row: those are not new goals.
  if exists (select 1 from goals where id = new.id and status = 'active') then
    return new;
  end if;
  perform pg_advisory_xact_lock(hashtext(new.user_id::text));
  if not is_pro_user(new.user_id) and (
       select count(*) from goals
        where user_id = new.user_id and id <> new.id and status = 'active'
     ) >= 3 then
    raise exception 'goal_limit' using errcode = 'P0001';
  end if;
  return new;
end $$;

create trigger goal_limit
  before insert or update on public.goals
  for each row execute function public.enforce_goal_limit();

-- Atomically charges one AI call. Returns 'pro', 'free', 'denied' (trial
-- used up) or 'rate_limited'. Free accounts get a 3-request trial, Pro 60 a
-- month; the daily and server-wide caps are safeguards for the Gemini bill.
create function public.consume_ai_call(p_user uuid) returns text
language plpgsql security definer set search_path = public as $$
declare
  p profiles%rowtype;
  this_month text := to_char(now() at time zone 'utc', 'YYYY-MM');
  used_today int;
  used_month int;
  pro boolean;
begin
  select * into p from profiles where id = p_user for update;
  if not found then
    return 'denied';
  end if;
  used_today := case when p.ai_day = current_date then p.ai_day_count else 0 end;
  used_month := case when p.ai_month = this_month then p.ai_month_count else 0 end;
  pro := is_pro_user(p_user);
  if not pro and p.ai_trial_used >= 3 then
    return 'denied';
  end if;
  if used_today >= 20 or (pro and used_month >= 60) then
    return 'rate_limited';
  end if;

  insert into ai_usage (month, calls) values (this_month, 1)
  on conflict (month) do update set calls = ai_usage.calls + 1
    where ai_usage.calls < (select monthly_ai_calls from app_limits);
  if not found then
    return 'rate_limited';
  end if;

  update profiles
     set ai_trial_used = ai_trial_used + case when pro then 0 else 1 end,
         ai_month = this_month,
         ai_month_count = used_month + case when pro then 1 else 0 end,
         ai_day = current_date,
         ai_day_count = used_today + 1
   where id = p_user;
  return case when pro then 'pro' else 'free' end;
end $$;

-- Gives back an allowance unit when the user got nothing for it. The daily and
-- server-wide counts stay: the model may still have been called.
create function public.refund_ai_call(p_user uuid, p_charge text) returns void
language sql security definer set search_path = public as $$
  update profiles
     set ai_trial_used = greatest(
           ai_trial_used - case when p_charge = 'free' then 1 else 0 end, 0),
         ai_month_count = greatest(
           ai_month_count - case when p_charge = 'pro' then 1 else 0 end, 0)
   where id = p_user
$$;

-- Webhooks can arrive late or twice; an older event never overwrites a newer one.
create function public.apply_subscription_event(
  p_user uuid, p_is_pro boolean, p_expires timestamptz, p_event_at timestamptz
) returns void
language sql security definer set search_path = public as $$
  update profiles
     set is_pro = p_is_pro, pro_expires_at = p_expires, rc_event_at = p_event_at
   where id = p_user and (rc_event_at is null or rc_event_at <= p_event_at)
$$;

revoke execute on function
  public.handle_new_user(),
  public.is_pro_user(uuid),
  public.enforce_goal_limit(),
  public.consume_ai_call(uuid),
  public.refund_ai_call(uuid, text),
  public.apply_subscription_event(uuid, boolean, timestamptz, timestamptz)
from public, anon, authenticated;

grant execute on function
  public.is_pro_user(uuid),
  public.consume_ai_call(uuid),
  public.refund_ai_call(uuid, text),
  public.apply_subscription_event(uuid, boolean, timestamptz, timestamptz)
to service_role;
