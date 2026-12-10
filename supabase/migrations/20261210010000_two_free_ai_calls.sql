-- Free accounts get two AI requests (was three). Everything else is unchanged.
create or replace function public.consume_ai_call(p_user uuid) returns text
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
  if not pro and p.ai_trial_used >= 2 then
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
