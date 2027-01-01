-- The "Leaving campus?" card on Home, for the weeks when many people leave. An admin turns it on for one campus or all. Safe to run twice.
-- The card is always in the profile; this only decides about Home.
set lock_timeout = '5s';
alter table public.campuses add column if not exists leaving_season boolean not null default false;

create or replace function public.set_leaving(p_on boolean, p_campus text default null) returns void language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); c text;
begin
  if p_on is null then raise exception 'Choose on or off.' using errcode = '22023'; end if;
  for c in update public.campuses set leaving_season = p_on where is_active and (p_campus is null or id = p_campus) and leaving_season is distinct from p_on returning id loop
    insert into public.admin_audit_logs (admin_id, admin_name, action, target, category, campus_id, details)
      values (auth.uid(), who, 'Changed a section', 'Leaving campus card', 'Content', c, case when p_on then 'shown on Home' else 'hidden from Home' end);
  end loop;
end $$;
revoke all on function public.set_leaving(boolean, text) from public, anon, authenticated;
grant execute on function public.set_leaving(boolean, text) to authenticated;
notify pgrst, 'reload schema';
