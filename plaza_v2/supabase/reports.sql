-- Reports: anyone signed in can report a post or a person, and staff decide what happens to it.
-- Needs paid_rules.sql first. Safe to run again.
--   bash apply_v2.sh reports.sql
-- The person who is reported is never told who reported them.

alter table public.reports
  add column if not exists title text,       -- as it was when reported, in case the post is changed or deleted
  add column if not exists owner_id uuid,
  add column if not exists campus_id text,
  add column if not exists outcome text,
  add column if not exists handled_by uuid,
  add column if not exists handled_at timestamptz;
alter table public.reports drop constraint if exists reports_target_type_check;
alter table public.reports add constraint reports_target_type_check
  check (target_type in ('housing', 'market', 'roommates', 'events', 'services', 'food', 'study', 'user', 'listing', 'message')); -- the last two: the first app
create index if not exists reports_open on public.reports (target_id) where status = 'pending';

-- Reports are only sent through send_report
drop policy if exists "Authenticated users can submit reports" on public.reports;
drop policy if exists "Users can insert reports." on public.reports;
drop policy if exists "Users can insert their own reports." on public.reports;
drop policy if exists "Users submit reports" on public.reports;
revoke insert, truncate on public.reports from public, anon, authenticated;
revoke all on public.reports from anon;

create or replace function public.reported_thing(p_kind text, p_id uuid, out title text, out owner_id uuid, out campus_id text, out status text)
returns record language plpgsql stable security definer set search_path = '' as $$
begin
  case p_kind
    when 'housing' then select l.title, l.owner_id, l.campus_id, l.status into title, owner_id, campus_id, status from public.listings l where l.id = p_id;
    when 'market' then select m.title, m.seller_id, m.campus_id, m.status into title, owner_id, campus_id, status from public.marketplace_listings m where m.id = p_id;
    when 'roommates' then select coalesce(r.user_name, 'Someone') || '''s roommate post', r.user_id, r.campus_id, r.status into title, owner_id, campus_id, status from public.roommate_requests r where r.id = p_id;
    when 'events' then select e.title, e.organizer_id, e.campus_id, e.status into title, owner_id, campus_id, status from public.campus_events e where e.id = p_id;
    when 'services' then select s.title, s.provider_id, s.campus_id, s.status into title, owner_id, campus_id, status from public.campus_services s where s.id = p_id;
    when 'food' then select k.name, k.user_id, k.campus_id, k.status into title, owner_id, campus_id, status from public.kitchen_chefs k where k.id = p_id;
    when 'study' then select concat_ws(' ', a.course_code, a.course_title), a.uploader_id, a.campus_id, case when a.is_verified then 'active' else 'waiting' end into title, owner_id, campus_id, status from public.academic_materials a where a.id = p_id;
    when 'user' then select coalesce(p.full_name, 'Plaza member'), p.id, p.campus_id, case when p.is_suspended then 'suspended' else 'active' end into title, owner_id, campus_id, status from public.profiles p where p.id = p_id;
    else null;
  end case;
end $$;
revoke all on function public.reported_thing(text, uuid) from public, anon, authenticated;

create or replace function public.send_report(p_kind text, p_id uuid, p_reason text, p_details text default null) returns void
language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); t record; note text := nullif(btrim(p_details), ''); first boolean;
begin
  if me is null then raise exception 'Sign in to report this.' using errcode = '42501'; end if;
  if p_reason is null or p_reason not in ('scam', 'fake', 'money', 'gone', 'rude', 'banned', 'wrong', 'other') then
    raise exception 'Choose what is wrong.' using errcode = 'P0001', hint = 'report_reason';
  end if;
  if p_reason = 'other' and note is null then raise exception 'Tell us what is wrong.' using errcode = 'P0001', hint = 'report_details'; end if;
  if length(note) > 500 then raise exception 'Keep it under 500 letters.' using errcode = 'P0001', hint = 'report_details'; end if;
  select * into t from public.reported_thing(p_kind, p_id);
  if t.title is null then raise exception 'This is no longer on Plaza.' using errcode = 'P0001', hint = 'report_gone'; end if;
  if t.owner_id = me then raise exception 'You can''t report yourself.' using errcode = 'P0001', hint = 'report_own'; end if;
  perform pg_advisory_xact_lock(hashtext('report' || me));
  if (select count(*) from public.reports r where r.reporter_id = me and r.created_at > now() - interval '1 day' and r.target_id <> p_id) >= 10 then
    raise exception 'You''ve sent a lot of reports today. Try again tomorrow, or message us on WhatsApp.' using errcode = 'P0001', hint = 'report_limit';
  end if;
  first := not exists (select 1 from public.reports r where r.target_id = p_id and r.status = 'pending');
  insert into public.reports as r (reporter_id, target_id, target_type, listing_id, listing_type, reason, description, status, title, owner_id, campus_id, created_at)
    values (me, p_id, p_kind, p_id::text, p_kind, p_reason, note, 'pending', t.title, t.owner_id, t.campus_id, now())
  on conflict (reporter_id, target_id) do update set target_type = excluded.target_type, listing_type = excluded.listing_type, reason = excluded.reason,
    description = excluded.description, status = 'pending', title = excluded.title, owner_id = excluded.owner_id, campus_id = excluded.campus_id,
    created_at = now(), outcome = null, handled_by = null, handled_at = null;
  if first then
    perform public.plaza_notify(p.id, 'report', 'New report', t.title || ' was reported. Check it in the admin panel.', '{}')
       from public.profiles p where p.role in ('moderator', 'admin', 'super_admin') and not coalesce(p.is_suspended, false) and p.id <> me and p.id is distinct from t.owner_id;
  end if;
end $$;

create or replace function public.need_staff() returns text language plpgsql stable security definer set search_path = '' as $$
declare n text;
begin
  select full_name into n from public.profiles where id = auth.uid() and role in ('moderator', 'admin', 'super_admin') and not coalesce(is_suspended, false);
  if not found then raise exception 'Only Plaza staff can do that.' using errcode = '42501'; end if;
  return coalesce(n, 'Staff');
end $$;

-- One entry for each thing reported, the most reported first
create or replace function public.open_reports(p_campus text default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.need_staff();
  return (select coalesce(jsonb_agg(to_jsonb(g) || jsonb_build_object(
      'title', coalesce(t.title, g.title), 'gone', t.title is null, 'state', t.status,
      'owner_name', o.full_name, 'owner_verified', coalesce(o.is_verified, false), 'owner_suspended', coalesce(o.is_suspended, false), 'owner_staff', coalesce(o.role in ('moderator', 'admin', 'super_admin'), false),
      'earlier', (select count(distinct r.target_id) from public.reports r where r.owner_id = g.owner_id and r.outcome in ('taken_down', 'suspended')),
      'tickets', case when g.kind = 'events' then (select count(*) from public.event_tickets e where e.event_id = g.id and e.status <> 'cancelled' and coalesce(e.price_paid, 0) > 0) else 0 end)
      order by g.people desc, g.latest desc), '[]')
    from (select r.target_type kind, r.target_id id, max(r.title) title, (array_agg(r.owner_id))[1] owner_id, max(r.campus_id) campus_id, count(*) people, max(r.created_at) latest,
        jsonb_agg(jsonb_build_object('reason', r.reason, 'details', r.description, 'by', coalesce(p.full_name, 'Deleted account'), 'at', r.created_at) order by r.created_at desc) said
      from public.reports r left join public.profiles p on p.id = r.reporter_id
      where r.status = 'pending' and (p_campus is null or coalesce(r.campus_id, p.campus_id) = p_campus) group by 1, 2) g
    left join lateral public.reported_thing(g.kind, g.id) t on true
    left join public.profiles o on o.id = coalesce(t.owner_id, g.owner_id));
end $$;

-- p_action: nothing | take_down | suspend (also takes the post down). Closes every open report about it.
create or replace function public.decide_report(p_kind text, p_id uuid, p_action text, p_note text default null) returns void
language plpgsql security definer set search_path = '' as $$
declare who text := public.need_staff(); t record; r record; note text := nullif(btrim(p_note), ''); owner uuid; name text; result text;
begin
  if p_action is null or p_action not in ('nothing', 'take_down', 'suspend') then raise exception 'Choose what to do.' using errcode = '22023'; end if;
  if length(note) > 300 then raise exception 'Keep the reason under 300 letters.' using errcode = '22023'; end if;
  perform 1 from public.reports x where x.target_id = p_id and x.target_type = p_kind and x.status = 'pending' for update;
  if not found then raise exception 'Someone already handled this report.' using errcode = 'P0001', hint = 'report_done'; end if;
  select * into t from public.reported_thing(p_kind, p_id);
  select coalesce(t.owner_id, max(x.owner_id::text)::uuid), coalesce(t.title, max(x.title), 'Post') into owner, name from public.reports x where x.target_id = p_id and x.status = 'pending';
  perform set_config('plaza.logged', '1', true); -- this function writes its own log entry
  if owner = auth.uid() then raise exception 'This is about you, so someone else on the team has to decide.' using errcode = '42501'; end if;

  if p_action <> 'nothing' and note is null then raise exception 'Write the reason. They will see it.' using errcode = '22023'; end if;
  if p_action = 'take_down' and p_kind in ('user', 'listing', 'message') then raise exception 'There is no post to take down.' using errcode = '22023'; end if;
  if p_action = 'suspend' or (p_action = 'take_down' and p_kind = 'study') then perform public.need_admin(); end if; -- only admins decide about papers
  if p_action = 'suspend' then
    if exists (select 1 from public.profiles p where p.id = owner and p.role in ('moderator', 'admin', 'super_admin')) then
      raise exception 'Remove them from the team first.' using errcode = '42501';
    end if;
    update public.profiles set is_suspended = true where id = owner;
    if not found then raise exception 'That account no longer exists.' using errcode = 'P0001'; end if;
  end if;
  if p_action <> 'nothing' then -- none of these can be put back by the owner
    case p_kind
      when 'housing' then update public.listings set status = 'delisted' where id = p_id;
      when 'market' then update public.marketplace_listings set status = 'delisted' where id = p_id;
      when 'roommates' then update public.roommate_requests set status = 'rejected' where id = p_id;
      when 'events' then update public.campus_events set status = 'rejected' where id = p_id;
      when 'services' then update public.campus_services set status = 'rejected' where id = p_id;
      when 'food' then update public.kitchen_chefs set status = 'archived' where id = p_id;
      when 'study' then update public.academic_materials set is_verified = false where id = p_id; -- back to the list of papers to check
      else null;
    end case;
  end if;

  result := case p_action when 'nothing' then 'nothing_wrong' when 'take_down' then 'taken_down' else 'suspended' end;
  for r in update public.reports set status = case p_action when 'nothing' then 'dismissed' else 'resolved' end, outcome = result, handled_by = auth.uid(), handled_at = now()
      where target_id = p_id and target_type = p_kind and status = 'pending' returning reporter_id loop
    perform public.plaza_notify(r.reporter_id, 'report', 'We checked your report',
      case p_action when 'nothing' then 'We looked at ' || name || ' and didn''t find a problem. Thanks for telling us.' else 'We looked at ' || name || ' and took action. Thanks for keeping Plaza safe.' end, '{}');
  end loop;
  if p_action = 'suspend' then
    perform public.plaza_notify(owner, 'report', 'Your account is suspended', note, '{}');
  elsif p_action = 'take_down' then
    perform public.plaza_notify(owner, 'report', 'We took down ' || name, note, '{}');
  end if;
  insert into public.admin_audit_logs (admin_id, admin_name, action, target, category, campus_id, target_id, target_user_id, details)
    values (auth.uid(), who, case p_action when 'nothing' then 'Report closed: nothing wrong' when 'take_down' then 'Took down a reported post' else 'Suspended a reported person' end, name, 'Content', t.campus_id, p_id, owner, note);
end $$;

-- A roommate post staff took down stays down (the other sections already have this rule)
create or replace function public.keep_roommate_down() returns trigger language plpgsql set search_path = '' as $$
begin
  if old.status = 'rejected' and new.status is distinct from old.status and current_user in ('authenticated', 'anon') and not public.is_admin() then
    raise exception 'Our team took this down, so it can''t be put back. Contact support if you think that''s wrong.' using errcode = 'P0001', hint = 'post_removed';
  end if;
  return new;
end $$;
drop trigger if exists keep_down on public.roommate_requests;
create trigger keep_down before update on public.roommate_requests for each row execute function public.keep_roommate_down();

revoke all on function public.send_report(text, uuid, text, text), public.need_staff(), public.open_reports(text), public.decide_report(text, uuid, text, text) from public, anon;
grant execute on function public.send_report(text, uuid, text, text), public.need_staff(), public.open_reports(text), public.decide_report(text, uuid, text, text) to authenticated;
notify pgrst, 'reload schema';
