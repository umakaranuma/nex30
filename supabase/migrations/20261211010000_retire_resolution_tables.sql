-- The owner approved replacing the resolution product in this same project.
-- Run only after the quote migration. This permanently removes old goal data.
-- Auth users, profiles, RevenueCat entitlement fields, and the new quote tables
-- are retained.

drop function if exists public.consume_ai_call(uuid);
drop function if exists public.refund_ai_call(uuid, text);

drop table if exists public.daily_logs;
drop table if exists public.measurements;
drop table if exists public.actions;
drop table if exists public.goals;
drop function if exists public.enforce_goal_limit();
drop table if exists public.app_limits;
drop table if exists public.ai_usage;

alter table public.profiles
  drop column if exists ai_trial_used,
  drop column if exists ai_month,
  drop column if exists ai_month_count,
  drop column if exists ai_day,
  drop column if exists ai_day_count;
