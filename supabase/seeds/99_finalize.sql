-- Nex30 SQL Editor seed. Run as project owner, after both migrations. UTF-8.
-- Run after every numbered batch. Run once for a version bump.
begin;
do $verify_seed$
begin
  if (select count(*) from public.quotes where quote_type = 'thirukkural') <> 1330
     or (select count(*) from public.quotes where id like 'nex30-%' and not is_pro) <> 10
     or (select count(*) from public.quotes where id like 'nex30-%' and is_pro) <> 10
     or (select count(*) from public.quotes where id like 'sagius-%') <> 50
     or (select count(*) from public.quotes where source_ref like '%Project Madurai') <> 795 then
    raise exception 'Incomplete Nex30 seed. Run every numbered seed file first.';
  end if;
end $verify_seed$;

update public.app_config
set quotes_version = quotes_version + 1,
    force_sync = false,
    updated_at = now()
where id = true;
commit;
select
  count(*) filter (where quote_type = 'thirukkural') as thirukkural,
  count(*) filter (where id like 'nex30-%' and not is_pro) as free_originals,
  count(*) filter (where id like 'nex30-%' and is_pro) as pro_originals,
  count(*) filter (where id like 'sagius-%') as sourced_quotes,
  count(*) filter (where source_ref like '%Project Madurai') as tamil_works,
  (select quotes_version from public.app_config where id = true) as quotes_version
from public.quotes;
