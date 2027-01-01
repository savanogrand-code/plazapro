-- Launch with the market, housing and roommates. Events, services, food and study say "coming soon" until an admin turns them on.
-- Needs section_rules.sql and admin_console.sql first. Safe to run again: it never changes what an admin has set since.
--   bash apply_v2.sh launch_sections.sql

-- ── Study becomes a part of Plaza with its own switch ────────────────────────
alter table public.sections drop constraint if exists sections_section_check;
alter table public.sections add constraint sections_section_check check (section in ('market', 'housing', 'roommates', 'events', 'services', 'food', 'study'));
alter table public.section_people drop constraint if exists section_people_section_check;
alter table public.section_people add constraint section_people_section_check check (section in ('market', 'housing', 'roommates', 'events', 'services', 'food', 'study'));

-- Only the first time, which is when Study has no switch yet
do $$ begin
  if not exists (select 1 from public.sections where section = 'study') then
    update public.sections set status = 'soon', updated_at = now() where section in ('events', 'services', 'food') and status = 'on';
  end if;
end $$;
insert into public.sections (campus_id, section, status, who_post, approval)
  select id, 'study', 'soon', 'everyone', 'every' from public.campuses on conflict do nothing;

create or replace function public.section_name(s text) returns text language sql immutable set search_path = '' as $$
  select case s when 'market' then 'The market' when 'housing' then 'Housing' when 'roommates' then 'Roommates' when 'events' then 'Events' when 'services' then 'Services' when 'study' then 'Study' else 'Food' end
$$;

-- A new campus starts with the same three
create or replace function public.add_campus_sections() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.sections (campus_id, section, status, who_post, approval) values
    (new.id, 'market', 'on', 'everyone', 'none'), (new.id, 'housing', 'on', 'hosts', 'none'), (new.id, 'roommates', 'on', 'everyone', 'none'),
    (new.id, 'events', 'soon', 'verified', 'none'), (new.id, 'services', 'soon', 'verified', 'none'), (new.id, 'food', 'soon', 'everyone', 'every'), (new.id, 'study', 'soon', 'everyone', 'every')
  on conflict do nothing;
  return new;
end $$;

-- The same count as before, and study papers
create or replace function public.section_posts(p_section text, p_user uuid, since timestamptz, live_only boolean) returns bigint
language sql security definer set search_path = '' as $$
  select count(*) from (
    select status, created_at from public.marketplace_listings where p_section = 'market' and seller_id = p_user
    union all select status, created_at from public.listings where p_section = 'housing' and owner_id = p_user
    union all select status, created_at from public.roommate_requests where p_section = 'roommates' and user_id = p_user
    union all select status, created_at from public.campus_events where p_section = 'events' and organizer_id = p_user
    union all select status, created_at from public.campus_services where p_section = 'services' and provider_id = p_user
    union all select case when is_verified then 'active' else 'pending_approval' end, created_at from public.academic_materials where p_section = 'study' and uploader_id = p_user) x
  where x.created_at > since and not (live_only and x.status in ('awaiting_payment', 'pending_approval', 'rejected', 'delisted'))
$$;

-- ── Papers follow the switch ─────────────────────────────────────────────────
drop policy if exists "Section open" on public.academic_materials;
create policy "Section open" on public.academic_materials as restrictive for select
  using (coalesce(campus_id, 'fulafia') in (select public.visible_campuses('study')) or uploader_id = auth.uid() or (select public.is_admin()));

-- paper_approval already keeps every new paper waiting for an admin
create or replace function public.guard_paper_section() returns trigger language plpgsql set search_path = '' as $$
declare r record;
begin
  if current_user not in ('authenticated', 'anon') or public.is_admin() then return new; end if;
  select * into r from public.posting_problem('study', coalesce(new.campus_id, 'fulafia'));
  if r.hint is not null then raise exception '%', r.message using errcode = 'P0001', hint = r.hint; end if;
  return new;
end $$;
drop trigger if exists guard_section on public.academic_materials;
create trigger guard_section before insert on public.academic_materials for each row execute function public.guard_paper_section();

-- It only reads. Saying so lets the front page ask with a plain link.
alter function public.my_sections(text) stable;

-- ── The switch ───────────────────────────────────────────────────────────────
-- Changes only the status, on one campus or on all. Prices, limits and who can post stay as they are.
create or replace function public.switch_section(p_section text, p_open boolean, p_campus text default null) returns int
language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); was record; n int := 0; want text := case when p_open then 'on' else 'soon' end;
begin
  if p_open is null or not exists (select 1 from public.sections where section = p_section and (p_campus is null or campus_id = p_campus)) then
    raise exception 'We can''t find that part of Plaza.' using errcode = '22023';
  end if;
  for was in select * from public.sections where section = p_section and (p_campus is null or campus_id = p_campus) and status <> want for update loop
    update public.sections set status = want, updated_at = now() where campus_id = was.campus_id and section = p_section;
    insert into public.admin_audit_logs (admin_id, admin_name, action, target, category, campus_id, details)
      values (auth.uid(), who, 'Changed a section', public.section_name(p_section), 'Content', was.campus_id, format('status %s → %s', was.status, want));
    n := n + 1;
  end loop;
  return n;
end $$;
revoke all on function public.switch_section(text, boolean, text), public.guard_paper_section(), public.add_campus_sections(), public.section_posts(text, uuid, timestamptz, boolean) from public, anon, authenticated;
grant execute on function public.switch_section(text, boolean, text) to authenticated;
