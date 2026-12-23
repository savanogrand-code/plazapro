-- The new admin (plaza_admin/): one request for each screen, and every action checked and logged here.
-- Needs reports.sql first. Safe to run again.
--   bash apply_v2.sh admin_console.sql
-- Also closes these holes: an admin could make themselves super admin, read every private chat without a trace,
-- and write their own log entries.

create extension if not exists pg_trgm with schema extensions;
create schema if not exists console; -- not reachable from the API
revoke all on schema console from public, anon, authenticated;

create table if not exists console.settings (id boolean primary key default true check (id), two_step_for_all boolean not null default false);
insert into console.settings default values on conflict do nothing;
create table if not exists console.notes (id uuid primary key default gen_random_uuid(), user_id uuid not null references public.profiles(id) on delete cascade,
  by_id uuid, by_name text, body text not null, created_at timestamptz not null default now());
create index if not exists notes_user on console.notes (user_id, created_at desc);

-- Fast lists and search, also with hundreds of thousands of rows
create index if not exists profiles_created on public.profiles (created_at desc);
create index if not exists listings_created on public.listings (created_at desc);
create index if not exists market_created on public.marketplace_listings (created_at desc);
create index if not exists roommates_created on public.roommate_requests (created_at desc);
create index if not exists events_created on public.campus_events (created_at desc);
create index if not exists services_created on public.campus_services (created_at desc);
create index if not exists kitchens_created on public.kitchen_chefs (created_at desc);
create index if not exists papers_created on public.academic_materials (created_at desc);
create index if not exists messages_created on public.messages (created_at desc);
create index if not exists payments_created on public.payments (created_at desc);
create index if not exists reports_owner on public.reports (owner_id);
create index if not exists conversations_p1 on public.conversations (participant_1, created_at desc);
create index if not exists conversations_p2 on public.conversations (participant_2);
create index if not exists audit_person on public.admin_audit_logs (target_user_id, created_at desc);
create index if not exists profiles_phone on public.profiles (phone_number) where phone_number is not null;
create index if not exists profiles_find on public.profiles using gin
  ((coalesce(full_name, '') || ' ' || coalesce(email, '') || ' ' || coalesce(phone_number, '') || ' ' || coalesce(username, '') || ' ' || coalesce(matric_number, '')) extensions.gin_trgm_ops);
create index if not exists listings_find on public.listings using gin (title extensions.gin_trgm_ops);
create index if not exists market_find on public.marketplace_listings using gin (title extensions.gin_trgm_ops);

-- ── Who is staff ─────────────────────────────────────────────────────────────
-- Someone who set up the second step has to have used it. A stolen password is then not enough, in this admin or anywhere else.
create or replace function public.second_step_ok() returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(auth.jwt() ->> 'aal', 'aal1') = 'aal2'
    or not (exists (select 1 from auth.mfa_factors f where f.user_id = auth.uid() and f.status = 'verified') or (select s.two_step_for_all from console.settings s))
$$;
create or replace function console.has_role(roles text[]) returns boolean language plpgsql stable security definer set search_path = '' as $$
begin -- the second step is only looked up for staff, so this costs other people nothing extra
  return exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = any (roles) and not coalesce(p.is_suspended, false)) and public.second_step_ok();
end $$;
create or replace function public.is_admin() returns boolean language plpgsql stable security definer set search_path = '' as $$ begin return console.has_role('{admin,super_admin}'); end $$;
create or replace function public.is_moderator() returns boolean language plpgsql stable security definer set search_path = '' as $$ begin return console.has_role('{moderator,admin,super_admin}'); end $$;
create or replace function public.is_staff_admin() returns boolean language plpgsql stable security definer set search_path = '' as $$ begin return console.has_role('{moderator,admin,super_admin}'); end $$;
create or replace function public.is_super_admin() returns boolean language plpgsql stable security definer set search_path = '' as $$ begin return console.has_role('{super_admin}'); end $$;

create or replace function console.need(roles text[], otherwise text) returns text language plpgsql stable security definer set search_path = '' as $$
declare n text;
begin
  select full_name into n from public.profiles where id = auth.uid() and role = any (roles) and not coalesce(is_suspended, false);
  if not found then raise exception '%', otherwise using errcode = '42501'; end if;
  if not public.second_step_ok() then raise exception 'Enter the code from your authenticator app first.' using errcode = '42501', hint = 'second_step'; end if;
  return coalesce(nullif(btrim(n), ''), 'Staff');
end $$;
create or replace function public.need_staff() returns text language plpgsql stable security definer set search_path = '' as $$ begin return console.need('{moderator,admin,super_admin}', 'Only Plaza staff can do that.'); end $$;
create or replace function public.need_admin() returns text language plpgsql stable security definer set search_path = '' as $$ begin return console.need('{admin,super_admin}', 'Only an admin can do that.'); end $$;
create or replace function console.need_super() returns text language plpgsql stable security definer set search_path = '' as $$ begin return console.need('{super_admin}', 'Only the super admin can do that.'); end $$;

-- Nobody can change roles or suspensions, or delete someone else, by writing to the table. The functions below do it, with a log entry.
create or replace function public.guard_staff_rows() returns trigger language plpgsql set search_path = '' as $$
declare staff text[] := '{moderator,admin,super_admin}';
begin
  if current_user in ('authenticated', 'anon') and public.is_admin() then
    if tg_op = 'DELETE' then
      if old.id is distinct from auth.uid() then raise exception 'Accounts can''t be deleted this way. Suspend the person instead.' using errcode = '42501'; end if;
    elsif new.is_admin is distinct from old.is_admin or new.is_suspended is distinct from old.is_suspended
      or (new.role is distinct from old.role and (new.role = any (staff) or old.role = any (staff)))
      or (new.user_type is distinct from old.user_type and new.user_type = any (staff)) then
      raise exception 'Use the Team or People page for this.' using errcode = '42501';
    end if;
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
drop trigger if exists guard_staff_rows on public.profiles;
create trigger guard_staff_rows before update or delete on public.profiles for each row execute function public.guard_staff_rows();

-- The log is written by the server only, and can't be changed
drop policy if exists "Admins insert audit logs" on public.admin_audit_logs;
drop policy if exists "Admins can insert audit logs" on public.admin_audit_logs;
drop policy if exists "Staff can insert audit logs" on public.admin_audit_logs;
revoke all on public.admin_audit_logs from anon;
revoke insert, update, delete, truncate on public.admin_audit_logs from authenticated;

create or replace function console.log(who text, p_action text, p_target text, p_category text, p_campus text default null, p_user uuid default null, p_id uuid default null, p_details text default null)
returns void language plpgsql security definer set search_path = '' as $$
begin
  perform set_config('plaza.logged', '1', true); -- so log_admin_action_trigger doesn't add a second, vaguer entry
  insert into public.admin_audit_logs (admin_id, admin_name, action, target, category, campus_id, target_user_id, target_id, details)
    values (auth.uid(), who, p_action, p_target, p_category, p_campus, p_user, p_id, p_details);
end $$;

-- Changes an admin makes straight to these tables (from the phone app, for example). Their own profile and posts aren't staff work.
create or replace function public.log_admin_action_trigger() returns trigger language plpgsql security definer set search_path = '' as $$
declare r jsonb := to_jsonb(case when tg_op = 'DELETE' then old else new end); owner uuid := coalesce(r ->> 'owner_id', r ->> 'seller_id', r ->> 'id')::uuid; who text;
begin
  if auth.uid() is not null and owner is distinct from auth.uid() and coalesce(current_setting('plaza.logged', true), '') = '' and public.is_admin() then
    select coalesce(full_name, 'Admin') into who from public.profiles where id = auth.uid();
    insert into public.admin_audit_logs (admin_id, admin_name, action, target, category, campus_id, target_user_id, target_id)
      values (auth.uid(), who, case tg_op when 'DELETE' then 'Deleted ' else 'Changed ' end || case tg_table_name when 'profiles' then 'a profile' when 'listings' then 'a lodge' else 'a market item' end,
        coalesce(r ->> 'title', r ->> 'full_name', r ->> 'id'), case tg_table_name when 'profiles' then 'User' else 'Content' end, r ->> 'campus_id', owner, (r ->> 'id')::uuid);
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;

-- Private chats are private: only the people in them. Staff use read_chat, which needs a report and a reason and is logged.
do $$ declare p record; begin
  for p in select * from pg_policies where schemaname = 'public' and tablename in ('messages', 'conversations') and qual like '% OR is_admin()%' loop
    execute format('alter policy %I on public.%I using %s', p.policyname, p.tablename, replace(p.qual, ' OR is_admin()', ''));
  end loop;
  if exists (select 1 from pg_policies where schemaname = 'public' and tablename in ('messages', 'conversations') and coalesce(qual, '') || coalesce(with_check, '') ~ 'is_admin|role') then
    raise exception 'A chat rule still lets staff in. Nothing was changed.';
  end if;
end $$;

-- ── Shared pieces ────────────────────────────────────────────────────────────
create or replace view console.posts as
  select 'housing' kind, id, title, owner_id, photos[1] photo, rent_amount::int price, campus_id, created_at, greatest(featured_until, boost_expires_at) boosted,
    case when status = 'active' then 'live' when status = 'pending_approval' then 'waiting' when status in ('delisted', 'rejected') then 'down' else 'closed' end state from public.listings
  union all select 'market', id, title, seller_id, photos[1], price::int, campus_id, created_at, greatest(featured_until, boost_expires_at),
    case when status = 'active' then 'live' when status = 'pending_approval' then 'waiting' when status in ('delisted', 'rejected') then 'down' else 'closed' end from public.marketplace_listings
  union all select 'roommates', id, coalesce(user_name, 'Someone') || coalesce(', ' || preferred_location, ''), user_id, photos[1], budget_max::int, campus_id, created_at, featured_until,
    case when status = 'active' then 'live' when status = 'pending_approval' then 'waiting' when status = 'rejected' then 'down' else 'closed' end from public.roommate_requests
  union all select 'events', id, title, organizer_id, banner_url, case when is_free then 0 else regular_price end, campus_id, created_at, featured_until,
    case when status = 'active' then 'live' when status = 'pending_approval' then 'waiting' when status = 'rejected' then 'down' else 'closed' end from public.campus_events
  union all select 'services', id, title, provider_id, portfolio_photos[1], starting_price::int, campus_id, created_at, featured_until,
    case when status = 'active' then 'live' when status = 'pending_approval' then 'waiting' when status = 'rejected' then 'down' else 'closed' end from public.campus_services
  union all select 'food', id, name, user_id, coalesce(nullif(banner_url, ''), avatar_url), null::int, campus_id, created_at, featured_until,
    case when status = 'active' then 'live' when status = 'pending_approval' then 'waiting' else 'down' end from public.kitchen_chefs
  union all select 'study', id, concat_ws(' ', course_code, course_title), uploader_id, null, null::int, campus_id, created_at, null::timestamptz,
    case when hidden_at is not null then 'down' when is_verified then 'live' else 'waiting' end from public.academic_materials;

-- What someone deciding should know about a person
create or replace function console.brief(p_user uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', p.id, 'name', p.full_name, 'photo', p.avatar_url, 'role', p.role, 'campus_id', p.campus_id, 'verified', coalesce(p.is_verified, false), 'suspended', coalesce(p.is_suspended, false),
    'joined', p.created_at, 'posts', (select count(*) from console.posts x where x.owner_id = p.id and x.state = 'live'),
    'reports', (select count(*) from public.reports r where r.owner_id = p.id), 'acted', (select count(distinct r.target_id) from public.reports r where r.owner_id = p.id and r.outcome in ('taken_down', 'suspended')),
    'rating', (select round(avg(v.rating), 1) from public.reviews v where v.reviewee_id = p.id), 'reviews', (select count(*) from public.reviews v where v.reviewee_id = p.id),
    'chats_week', (select count(*) from public.conversations c where c.participant_1 = p.id and c.created_at > now() - interval '7 days'))
  from public.profiles p where p.id = p_user
$$;

create or replace function console.take_down(p_kind text, p_id uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  case p_kind
    when 'housing' then update public.listings set status = 'delisted' where id = p_id;
    when 'market' then update public.marketplace_listings set status = 'delisted' where id = p_id;
    when 'roommates' then update public.roommate_requests set status = 'rejected' where id = p_id;
    when 'events' then update public.campus_events set status = 'rejected' where id = p_id;
    when 'services' then update public.campus_services set status = 'rejected' where id = p_id;
    when 'food' then update public.kitchen_chefs set status = 'archived' where id = p_id;
    when 'study' then update public.academic_materials set is_verified = false where id = p_id;
    else raise exception 'We can''t find that post.' using errcode = 'P0001';
  end case;
end $$;

-- ── Screens ──────────────────────────────────────────────────────────────────
-- Who is signed in. null: not staff. Works before the second step, so the admin can ask for it.
create or replace function public.console_me() returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', p.id, 'name', coalesce(nullif(btrim(p.full_name), ''), 'Staff'), 'photo', p.avatar_url, 'role', p.role, 'ok', public.second_step_ok(),
    'enrolled', exists (select 1 from auth.mfa_factors f where f.user_id = p.id and f.status = 'verified'), 'two_step_for_all', (select s.two_step_for_all from console.settings s),
    'campuses', (select jsonb_agg(jsonb_build_object('id', c.id, 'name', c.name, 'short', c.short_name, 'open', c.is_active) order by c.is_active desc, c.short_name) from public.campuses c))
  from public.profiles p where p.id = auth.uid() and p.role in ('moderator', 'admin', 'super_admin') and not coalesce(p.is_suspended, false)
$$;

create or replace function public.console_waiting(p_campus text default null) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare a boolean := public.is_admin();
begin
  perform public.need_staff();
  return jsonb_build_object(
    'report', (select count(distinct r.target_id) from public.reports r where r.status = 'pending' and (p_campus is null or r.campus_id = p_campus)),
    'id', case when a then (select count(*) from public.user_kyc k join public.profiles p on p.id = k.user_id where k.status = 'pending' and (p_campus is null or p.campus_id = p_campus)) else 0 end,
    'post', case when a then (select count(*) from public.waiting_posts(p_campus)) else 0 end,
    'paper', case when a then (select count(*) from public.academic_materials m where not m.is_verified and m.hidden_at is null and (p_campus is null or m.campus_id = p_campus)) else 0 end,
    'payout', case when a then (select count(*) from public.event_money() m where m.state = 'ready' and (p_campus is null or m.campus_id = p_campus)) else 0 end,
    'done_today', (select count(*) from public.admin_audit_logs l where l.admin_id = auth.uid() and l.created_at > date_trunc('day', now() at time zone 'Africa/Lagos') at time zone 'Africa/Lagos'
      and (l.action like 'Report closed%' or l.action like '%reported%' or l.action in ('Approved a post', 'Rejected a post', 'kyc_status_transition', 'Approved a paper', 'Refused a paper', 'Paid an organizer'))));
end $$;

-- The desk: everything that needs a decision, with what the person deciding should know
create or replace function public.console_desk(p_campus text default null) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare a boolean := public.is_admin(); all_of jsonb;
begin
  perform public.need_staff();
  select jsonb_agg(jsonb_build_object('type', 'report', 'key', 'report' || (r ->> 'id'), 'at', r ->> 'latest', 'data', r || jsonb_build_object('photo', x.photo, 'price', x.price), 'person', console.brief((r ->> 'owner_id')::uuid)) order by n)
    into all_of from jsonb_array_elements(public.open_reports(p_campus)) with ordinality q(r, n) left join console.posts x on x.kind = r ->> 'kind' and x.id = (r ->> 'id')::uuid where n <= 50;
  all_of := coalesce(all_of, '[]');
  if a then
    all_of := all_of || coalesce((select jsonb_agg(jsonb_build_object('type', 'id', 'key', 'id' || k.user_id, 'at', k.submitted_at, 'person', console.brief(k.user_id), 'data',
        jsonb_build_object('id', k.user_id, 'title', p.full_name, 'kind', k.kind, 'campus_id', p.campus_id, 'matric', k.matric_number, 'email', p.email, 'seen', k.submitted_at,
          'photos', jsonb_strip_nulls(jsonb_build_object('Student ID', k.student_id_url, 'Government ID', k.nin_url, 'Selfie with ID', k.selfie_with_id_url, 'Property document', k.property_doc_url)),
          'warnings', (public.admin_kyc_review(k.user_id) -> 'warnings')
            || case when p.phone_number is not null and exists (select 1 from public.profiles o where o.phone_number = p.phone_number and o.id <> p.id) then '["Another account uses the same phone number."]'::jsonb else '[]' end
            || case when p.created_at > now() - interval '2 days' then '["This account is less than two days old."]'::jsonb else '[]' end)) order by k.submitted_at)
      from (select * from public.user_kyc k0 where k0.status = 'pending' and (p_campus is null or exists (select 1 from public.profiles z where z.id = k0.user_id and z.campus_id = p_campus)) order by k0.submitted_at limit 50) k
      join public.profiles p on p.id = k.user_id), '[]')
    || coalesce((select jsonb_agg(jsonb_build_object('type', 'post', 'key', 'post' || w.id, 'at', w.created_at, 'person', console.brief(w.owner_id), 'data', to_jsonb(w)) order by w.created_at) from (select * from public.waiting_posts(p_campus) order by created_at limit 50) w), '[]')
    || coalesce((select jsonb_agg(jsonb_build_object('type', 'paper', 'key', 'paper' || m.id, 'at', m.created_at, 'person', console.brief(m.uploader_id), 'data', to_jsonb(m) || jsonb_build_object('title', concat_ws(' ', m.course_code, m.course_title),
        'like_it', (select count(*) from public.academic_materials o where o.is_verified and o.id <> m.id and o.campus_id = m.campus_id and o.course_code = m.course_code and o.session_year = m.session_year))) order by m.created_at)
      from (select * from public.academic_materials m0 where not m0.is_verified and m0.hidden_at is null and (p_campus is null or m0.campus_id = p_campus) order by m0.created_at limit 50) m), '[]')
    || coalesce((select jsonb_agg(jsonb_build_object('type', 'payout', 'key', 'payout' || (e ->> 'event_id'), 'at', e ->> 'event_date', 'person', console.brief((e ->> 'organizer_id')::uuid), 'data', e))
      from jsonb_array_elements(public.admin_payouts(p_campus) -> 'events') e where e ->> 'state' = 'ready'), '[]');
  end if;
  return all_of;
end $$;

create or replace function public.console_home(p_campus text default null) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare a boolean := public.is_admin(); today timestamptz := date_trunc('day', now() at time zone 'Africa/Lagos') at time zone 'Africa/Lagos';
begin
  perform public.need_staff();
  return jsonb_build_object(
    'people', (select count(*) from public.profiles p where p_campus is null or p.campus_id = p_campus),
    'here_today', (select count(distinct s.user_id) from auth.sessions s join public.profiles p on p.id = s.user_id where coalesce(s.refreshed_at at time zone 'UTC', s.created_at) > today and (p_campus is null or p.campus_id = p_campus)),
    'live', (select coalesce(jsonb_object_agg(kind, n), '{}') from (select x.kind, count(*) n from console.posts x where x.state = 'live' and (p_campus is null or x.campus_id = p_campus) group by 1) z),
    'sections', (select coalesce(jsonb_object_agg(section, st), '{}') from (select s.section, case when bool_or(s.status = 'on') then 'on' else min(s.status) end st from public.sections s join public.campuses c on c.id = s.campus_id
      where (p_campus is null and c.is_active) or s.campus_id = p_campus group by 1) z),
    'money_month', case when a then (select coalesce(sum(y.amount), 0) from public.payments y left join public.profiles p on p.id = y.user_id where y.status in ('success', 'paid') and y.created_at > date_trunc('month', now()) and (p_campus is null or p.campus_id = p_campus)) end,
    -- One pass over the month for each count, however many people there are
    'days', (select jsonb_agg(jsonb_build_object('day', d.day, 'people', coalesce(n.people, 0), 'posts', coalesce(n.posts, 0), 'messages', coalesce(n.messages, 0)) order by d.day)
      from (select (today at time zone 'Africa/Lagos')::date - i as day from generate_series(0, 29) i) d
      left join (select (e.at at time zone 'Africa/Lagos')::date as day, count(*) filter (where e.k = 1) people, count(*) filter (where e.k = 2) posts, count(*) filter (where e.k = 3) messages from (
          select 1 k, p.created_at at from public.profiles p where p.created_at >= today - interval '29 days' and (p_campus is null or p.campus_id = p_campus)
          union all select 2, x.created_at from console.posts x where x.created_at >= today - interval '29 days' and (p_campus is null or x.campus_id = p_campus)
          union all select 3, m.created_at from public.messages m where p_campus is null and m.created_at >= today - interval '29 days'
          union all select 3, m.created_at from public.messages m join public.profiles p on p.id = m.sender_id where p.campus_id = p_campus and m.created_at >= today - interval '29 days'
        ) e group by 1) n on n.day = d.day),
    'campuses', (select jsonb_agg(jsonb_build_object('id', c.id, 'short', c.short_name, 'open', c.is_active, 'people', (select count(*) from public.profiles p where p.campus_id = c.id)) order by c.is_active desc, c.short_name) from public.campuses c),
    'feed', (select coalesce(jsonb_agg(to_jsonb(f) order by f.at desc), '[]') from (select * from (
        (select 'joined' what, p.id, p.full_name who, null::text about, null::text kind, p.created_at at from public.profiles p where p_campus is null or p.campus_id = p_campus order by p.created_at desc limit 15)
        union all (select 'posted', x.id, p.full_name, x.title, x.kind, x.created_at from (select * from console.posts y where p_campus is null or y.campus_id = p_campus order by y.created_at desc limit 15) x left join public.profiles p on p.id = x.owner_id)
        union all (select 'paid', y.user_id, p.full_name, y.amount::text, y.purpose, coalesce(y.paid_at, y.created_at) from public.payments y left join public.profiles p on p.id = y.user_id where a and y.status in ('success', 'paid') and (p_campus is null or p.campus_id = p_campus) order by y.created_at desc limit 10)
        union all (select 'reviewed', v.reviewee_id, p.full_name, v.rating::text, null, v.created_at from public.reviews v left join public.profiles p on p.id = v.reviewer_id where p_campus is null or p.campus_id = p_campus order by v.created_at desc limit 10)
      ) u order by at desc limit 20) f));
end $$;

-- Things nobody reported yet but that look odd
create or replace function public.console_watch(p_campus text default null) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.need_staff();
  return (select coalesce(jsonb_agg(to_jsonb(w) || jsonb_build_object('name', coalesce(p.full_name, 'Someone'), 'photo', p.avatar_url) order by w.weight desc, w.id), '[]') from (
      select (array_agg(o.id order by o.created_at desc))[1] id, 'Uses the same phone number as ' || case when count(*) = 2 then 'another account' else (count(*) - 1) || ' other accounts' end why, 3 weight
        from public.profiles o where o.phone_number is not null and length(o.phone_number) > 6 group by o.phone_number having count(*) > 1
      union all select x.owner_id, 'Posted ' || count(*) || ' times in one day', 2 from console.posts x where x.created_at > now() - interval '1 day' and x.owner_id is not null group by 1 having count(*) >= 10
      union all select c.participant_1, 'Started ' || count(*) || ' chats in one day', 2 from public.conversations c where c.created_at > now() - interval '1 day' group by 1 having count(*) >= 15
      union all select r.owner_id, 'Acted on ' || count(distinct r.target_id) || ' times after reports', 4 from public.reports r where r.outcome = 'taken_down' and r.owner_id is not null group by 1 having count(distinct r.target_id) >= 2
      union all select x.owner_id, 'Suspended, but still has ' || count(*) || case when count(*) = 1 then ' live post' else ' live posts' end, 5 from console.posts x join public.profiles s on s.id = x.owner_id and s.is_suspended where x.state = 'live' group by 1
    ) w join public.profiles p on p.id = w.id where (p_campus is null or p.campus_id = p_campus) and (not coalesce(p.is_suspended, false) or w.weight = 5));
end $$;

create or replace function public.console_people(p_campus text default null, p_filter text default 'all', p_q text default null, p_before timestamptz default null, p_before_id uuid default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare a boolean := public.is_admin(); q text := '%' || replace(replace(replace(btrim(coalesce(p_q, '')), '\', '\\'), '%', '\%'), '_', '\_') || '%';
begin
  perform public.need_staff();
  return (select coalesce(jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'photo', p.avatar_url, 'role', p.role, 'campus_id', p.campus_id, 'verified', coalesce(p.is_verified, false), 'status', p.verification_status,
      'suspended', coalesce(p.is_suspended, false), 'created_at', p.created_at, 'email', case when a then p.email end, 'phone', case when a then p.phone_number end) order by p.created_at desc, p.id desc), '[]')
    from (select * from public.profiles p where (p_campus is null or p.campus_id = p_campus)
      and (q = '%%' or (case when a then true else p.full_name ilike q or p.username ilike q end
        and (coalesce(full_name, '') || ' ' || coalesce(email, '') || ' ' || coalesce(phone_number, '') || ' ' || coalesce(username, '') || ' ' || coalesce(matric_number, '')) ilike q))
      and case p_filter when 'new' then p.created_at > now() - interval '7 days' when 'waiting' then p.verification_status = 'pending' when 'verified' then coalesce(p.is_verified, false) when 'unverified' then not coalesce(p.is_verified, false)
        when 'hosts' then p.role in ('landlord', 'both') when 'suspended' then coalesce(p.is_suspended, false) when 'staff' then p.role in ('moderator', 'admin', 'super_admin') else true end
      and (p_before is null or (p.created_at, p.id) < (p_before, p_before_id)) order by p.created_at desc, p.id desc limit 50) p);
end $$;

create or replace function public.console_person(p_id uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare a boolean := public.is_admin(); p public.profiles;
begin
  perform public.need_staff();
  select * into p from public.profiles where id = p_id;
  if p.id is null then return null; end if;
  return console.brief(p_id) || jsonb_build_object('status', p.verification_status, 'username', p.username, 'department', p.department, 'level', p.level, 'bio', p.bio,
    'post_list', (select coalesce(jsonb_agg(to_jsonb(x) order by x.created_at desc), '[]') from (select * from console.posts x0 where x0.owner_id = p_id order by x0.created_at desc limit 60) x),
    'report_list', (select coalesce(jsonb_agg(jsonb_build_object('title', r.title, 'kind', r.target_type, 'reason', r.reason, 'details', r.description, 'status', r.status, 'outcome', r.outcome, 'at', r.created_at) order by r.created_at desc), '[]')
      from (select * from public.reports r0 where r0.owner_id = p_id order by r0.created_at desc limit 30) r),
    'notes', (select coalesce(jsonb_agg(jsonb_build_object('id', n.id, 'by', n.by_name, 'body', n.body, 'at', n.created_at) order by n.created_at desc), '[]') from console.notes n where n.user_id = p_id),
    'sections', (select coalesce(jsonb_object_agg(s.section, s.access), '{}') from public.section_people s where s.user_id = p_id))
  || case when not a then '{}'::jsonb else jsonb_build_object('email', p.email, 'phone', p.phone_number, 'matric', p.matric_number,
    'last_seen', (select max(coalesce(s.refreshed_at at time zone 'UTC', s.created_at)) from auth.sessions s where s.user_id = p_id), 'locked', (select u.banned_until > now() from auth.users u where u.id = p_id),
    'same_phone', (select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'name', o.full_name)), '[]') from public.profiles o where o.phone_number = p.phone_number and o.id <> p.id),
    'id_check', (select jsonb_build_object('status', k.status, 'kind', k.kind, 'sent', k.submitted_at, 'decided', k.reviewed_at, 'reason', k.rejection_reason, 'photos_deleted', k.documents_deleted_at,
      'has_photos', k.nin_url is not null or k.student_id_url is not null) from public.user_kyc k where k.user_id = p_id),
    'payments', (select coalesce(jsonb_agg(jsonb_build_object('amount', y.amount, 'purpose', y.purpose, 'status', y.status, 'reference', y.reference, 'at', y.created_at) order by y.created_at desc), '[]') from (select * from public.payments y0 where y0.user_id = p_id order by y0.created_at desc limit 20) y),
    'log', (select coalesce(jsonb_agg(jsonb_build_object('by', l.admin_name, 'action', l.action, 'target', l.target, 'details', l.details, 'at', l.created_at) order by l.created_at desc), '[]') from (select * from public.admin_audit_logs l0 where l0.target_user_id = p_id order by l0.created_at desc limit 20) l)) end;
end $$;

create or replace function public.console_posts(p_campus text default null, p_kind text default null, p_state text default null, p_q text default null, p_before timestamptz default null, p_before_id uuid default null) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare q text := '%' || replace(replace(replace(btrim(coalesce(p_q, '')), '\', '\\'), '%', '\%'), '_', '\_') || '%';
begin
  perform public.need_staff();
  return (select coalesce(jsonb_agg(to_jsonb(x) || jsonb_build_object('owner', o.full_name, 'owner_verified', coalesce(o.is_verified, false), 'reports', (select count(*) from public.reports r where r.target_id = x.id and r.status = 'pending')) order by x.created_at desc, x.id desc), '[]')
    from (select * from console.posts x0 where (p_campus is null or x0.campus_id = p_campus) and (p_kind is null or x0.kind = p_kind) and (p_state is null or x0.state = p_state or (p_state = 'boosted' and x0.boosted > now()))
      and (q = '%%' or x0.title ilike q) and (p_before is null or (x0.created_at, x0.id) < (p_before, p_before_id)) order by x0.created_at desc, x0.id desc limit 50) x
    left join public.profiles o on o.id = x.owner_id);
end $$;

create or replace function public.console_post(p_kind text, p_id uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x console.posts; body jsonb; t text := case p_kind when 'housing' then 'listings' when 'market' then 'marketplace_listings' when 'roommates' then 'roommate_requests' when 'events' then 'campus_events'
  when 'services' then 'campus_services' when 'food' then 'kitchen_chefs' when 'study' then 'academic_materials' end;
begin
  perform public.need_staff();
  select * into x from console.posts p where p.kind = p_kind and p.id = p_id;
  if x.id is null then return null; end if;
  execute format('select to_jsonb(r) from public.%I r where id = $1', t) into body using p_id;
  return to_jsonb(x) || jsonb_build_object('person', console.brief(x.owner_id), 'about', coalesce(body ->> 'description', body ->> 'bio_note', body ->> 'bio'),
    'photos', case when jsonb_typeof(body -> 'photos') = 'array' then body -> 'photos' when jsonb_typeof(body -> 'portfolio_photos') = 'array' then body -> 'portfolio_photos' when x.photo is not null then jsonb_build_array(x.photo) else '[]' end,
    'facts', jsonb_strip_nulls(jsonb_build_object('Category', body ->> 'category', 'Condition', body ->> 'condition', 'Where', coalesce(nullif(body ->> 'address', ''), body ->> 'location_text', body ->> 'venue', body ->> 'preferred_location', body ->> 'lodge_name', body ->> 'location'),
      'When', body ->> 'event_date', 'Going', body ->> 'attendees_count', 'Session', body ->> 'session_year', 'Type', replace(body ->> 'material_type', '_', ' '), 'Level', body ->> 'level')),
    'file_url', body ->> 'file_url', 'dishes', case when p_kind = 'food' then (select coalesce(jsonb_agg(jsonb_build_object('name', f.name, 'price', f.price) order by f.name), '[]') from public.food_items f where f.kitchen_id::text = p_id::text) end,
    'report_list', (select coalesce(jsonb_agg(jsonb_build_object('reason', r.reason, 'details', r.description, 'status', r.status, 'at', r.created_at) order by r.created_at desc), '[]') from public.reports r where r.target_id = p_id),
    'log', (select coalesce(jsonb_agg(jsonb_build_object('by', l.admin_name, 'action', l.action, 'details', l.details, 'at', l.created_at) order by l.created_at desc), '[]') from public.admin_audit_logs l where l.target_id = p_id));
end $$;

create or replace function public.console_find(p_q text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.need_staff();
  if length(btrim(coalesce(p_q, ''))) < 2 then return '{"people":[],"posts":[],"payments":[]}'; end if;
  return jsonb_build_object('people', (select coalesce(jsonb_agg(e), '[]') from (select e from jsonb_array_elements(public.console_people(p_q => p_q)) e limit 6) z),
    'posts', (select coalesce(jsonb_agg(e), '[]') from (select e from jsonb_array_elements(public.console_posts(p_q => p_q)) e limit 6) z),
    'payments', case when public.is_admin() then (select coalesce(jsonb_agg(to_jsonb(z)), '[]') from (select y.reference, y.amount, y.status, y.user_id, p.full_name name from public.payments y left join public.profiles p on p.id = y.user_id where y.reference ilike btrim(p_q) || '%' limit 5) z) else '[]' end);
end $$;

create or replace function public.console_money(p_campus text default null) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.need_admin();
  return public.admin_payouts(p_campus) || jsonb_build_object(
    'months', (select jsonb_agg(jsonb_build_object('month', m::date, 'amount', (select coalesce(sum(y.amount), 0) from public.payments y left join public.profiles p on p.id = y.user_id
        where y.status in ('success', 'paid') and y.created_at >= m and y.created_at < m + interval '1 month' and (p_campus is null or p.campus_id = p_campus))) order by m) from generate_series(date_trunc('month', now()) - interval '5 months', date_trunc('month', now()), interval '1 month') m),
    'by_purpose', (select coalesce(jsonb_agg(to_jsonb(z) order by z.amount desc), '[]') from (select y.purpose, sum(y.amount) amount, count(*) n from public.payments y left join public.profiles p on p.id = y.user_id
        where y.status in ('success', 'paid') and y.created_at >= date_trunc('month', now()) and (p_campus is null or p.campus_id = p_campus) group by 1) z),
    'payments', (select coalesce(jsonb_agg(to_jsonb(z) order by z.created_at desc), '[]') from (select y.id, y.user_id, p.full_name name, y.amount, y.purpose, y.status, y.reference, y.channel, y.created_at from public.payments y left join public.profiles p on p.id = y.user_id
        where p_campus is null or p.campus_id = p_campus order by y.created_at desc limit 100) z));
end $$;

create or replace function public.console_controls() returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.need_admin();
  return jsonb_build_object('sections', (select jsonb_agg(to_jsonb(s)) from public.sections s), 'prices', (select jsonb_agg(to_jsonb(s)) from public.prices s),
    'campuses', (select jsonb_agg(to_jsonb(c) || jsonb_build_object('people', (select count(*) from public.profiles p where p.campus_id = c.id)) order by c.is_active desc, c.short_name) from public.campuses c),
    'people', (select coalesce(jsonb_agg(jsonb_build_object('user_id', s.user_id, 'section', s.section, 'access', s.access, 'name', p.full_name) order by p.full_name), '[]') from public.section_people s join public.profiles p on p.id = s.user_id),
    'requests', (select coalesce(jsonb_agg(to_jsonb(z) order by z.n desc), '[]') from (select upper(btrim(r.campus_name)) name, count(*) n from public.campus_requests r group by 1 order by 2 desc limit 30) z));
end $$;

create or replace function public.console_team() returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.need_admin();
  return jsonb_build_object('two_step_for_all', (select s.two_step_for_all from console.settings s),
    'staff', (select jsonb_agg(jsonb_build_object('id', p.id, 'name', p.full_name, 'photo', p.avatar_url, 'email', p.email, 'role', p.role, 'suspended', coalesce(p.is_suspended, false),
        'two_step', exists (select 1 from auth.mfa_factors f where f.user_id = p.id and f.status = 'verified'), 'last_sign_in', u.last_sign_in_at,
        'actions', (select count(*) from public.admin_audit_logs l where l.admin_id = p.id and l.created_at > now() - interval '30 days')) order by array_position(array['super_admin', 'admin', 'moderator'], p.role), p.full_name)
      from public.profiles p left join auth.users u on u.id = p.id where p.role in ('moderator', 'admin', 'super_admin')),
    'ambassadors', (select coalesce(jsonb_agg(jsonb_build_object('user_id', b.user_id, 'name', p.full_name, 'photo', p.avatar_url, 'code', b.referral_code, 'rate', b.commission_rate, 'status', b.status, 'referrals', b.total_referrals, 'campus_id', b.campus_id) order by b.created_at), '[]')
      from public.campus_ambassadors b left join public.profiles p on p.id = b.user_id));
end $$;

create or replace function public.console_log(p_campus text default null, p_q text default null, p_by uuid default null, p_before timestamptz default null) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.need_admin();
  return (select coalesce(jsonb_agg(to_jsonb(z) || jsonb_build_object('person', p.full_name) order by z.created_at desc), '[]') from (select * from public.admin_audit_logs l where (p_campus is null or l.campus_id = p_campus) and (p_by is null or l.admin_id = p_by)
    and (coalesce(btrim(p_q), '') = '' or strpos(lower(concat_ws(' ', l.action, l.target, l.details, l.admin_name)), lower(btrim(p_q))) > 0) and (p_before is null or l.created_at < p_before) order by l.created_at desc limit 60) z
    left join public.profiles p on p.id = z.target_user_id);
end $$;

create or replace function public.console_health() returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.need_admin();
  return jsonb_build_object('database', pg_database_size(current_database()), 'connections', (select count(*) from pg_stat_activity where datname = current_database()), 'max_connections', current_setting('max_connections')::int,
    'last_payment', (select max(created_at) from public.payments), 'last_message', (select max(created_at) from public.messages), 'last_signup', (select max(created_at) from public.profiles), 'phones', (select count(*) from public.push_tokens),
    'tables', (select jsonb_agg(to_jsonb(z)) from (select relname name, pg_total_relation_size(relid) size, n_live_tup n from pg_stat_user_tables where schemaname = 'public' order by 2 desc limit 6) z));
end $$;

-- ── Actions ──────────────────────────────────────────────────────────────────
create or replace function console.reason(p text) returns text language plpgsql immutable set search_path = '' as $$
begin
  if nullif(btrim(p), '') is null then raise exception 'Write the reason. They will see it.' using errcode = 'P0001'; end if;
  if length(btrim(p)) > 300 then raise exception 'Keep the reason under 300 letters.' using errcode = 'P0001'; end if;
  return btrim(p);
end $$;

-- p_items: [{"kind": "market", "id": "…"}], up to 100. Returns how many changed.
create or replace function public.console_act(p_items jsonb, p_action text, p_reason text default null) returns int language plpgsql security definer set search_path = '' as $$
declare who text := public.need_staff(); x record; n int := 0; note text;
begin
  if p_action is null or p_action not in ('take_down', 'restore') then raise exception 'Choose what to do.' using errcode = 'P0001'; end if;
  if p_action = 'restore' then perform public.need_admin(); else note := console.reason(p_reason); end if;
  if jsonb_typeof(p_items) is distinct from 'array' or jsonb_array_length(p_items) not between 1 and 100 then raise exception 'Choose 1 to 100 posts.' using errcode = 'P0001'; end if;
  for x in select distinct p.* from jsonb_array_elements(p_items) i join console.posts p on p.kind = i ->> 'kind' and p.id = (i ->> 'id')::uuid loop
    if p_action = 'take_down' then
      if x.state = 'down' or (x.kind = 'study' and x.state = 'waiting') then continue; end if;
      if x.kind = 'study' then perform public.need_admin(); end if;
      perform console.take_down(x.kind, x.id);
      perform public.plaza_notify(x.owner_id, 'report', 'We took down ' || x.title, note, '{}');
    else
      if x.state <> 'down' then continue; end if;
      case x.kind
        when 'housing' then update public.listings set status = 'active' where id = x.id;
        when 'market' then update public.marketplace_listings set status = 'active' where id = x.id;
        when 'roommates' then update public.roommate_requests set status = 'active' where id = x.id;
        when 'events' then update public.campus_events set status = 'active' where id = x.id;
        when 'services' then update public.campus_services set status = 'active' where id = x.id;
        when 'food' then update public.kitchen_chefs set status = 'active' where id = x.id;
        when 'study' then update public.academic_materials set hidden_at = null where id = x.id;
      end case;
      perform public.plaza_notify(x.owner_id, 'system', x.title || ' is back on Plaza', 'People can see it again.', '{}');
    end if;
    perform console.log(who, case p_action when 'restore' then 'Put a post back' else 'Took down a post' end, x.title, 'Content', x.campus_id, x.owner_id, x.id, note);
    n := n + 1;
  end loop;
  return n;
end $$;

create or replace function public.console_suspend(p_user uuid, p_on boolean, p_reason text default null, p_hide_posts boolean default false, p_lock_out boolean default false) returns void language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); p public.profiles; note text; x record;
begin
  select * into p from public.profiles where id = p_user for update;
  if p.id is null then raise exception 'That account no longer exists.' using errcode = 'P0001'; end if;
  if p.role in ('moderator', 'admin', 'super_admin') then raise exception 'Remove them from the team first.' using errcode = '42501'; end if;
  perform set_config('plaza.logged', '1', true);
  if p_on then
    note := console.reason(p_reason);
    update public.profiles set is_suspended = true where id = p_user;
    if p_hide_posts then for x in select kind, id from console.posts z where z.owner_id = p_user and z.state in ('live', 'waiting', 'closed') and z.kind <> 'study' loop perform console.take_down(x.kind, x.id); end loop; end if;
    if p_lock_out then
      update auth.users set banned_until = now() + interval '100 years' where id = p_user;
      delete from auth.sessions where user_id = p_user;
    end if;
    perform public.plaza_notify(p_user, 'report', 'Your account is suspended', note, '{}');
  else
    update public.profiles set is_suspended = false where id = p_user;
    update auth.users set banned_until = null where id = p_user and banned_until is not null;
    perform public.plaza_notify(p_user, 'system', 'Your account is open again', 'You can post on Plaza again.', '{}');
  end if;
  perform console.log(who, case when p_on then 'Suspended a person' else 'Ended a suspension' end, coalesce(p.full_name, 'Someone'), 'User', p.campus_id, p_user, null,
    concat_ws('. ', note, case when p_on and p_hide_posts then 'Posts taken down' end, case when p_on and p_lock_out then 'Locked out' end));
end $$;

create or replace function public.console_note(p_user uuid, p_body text) returns void language plpgsql security definer set search_path = '' as $$
declare who text := public.need_staff();
begin
  if length(btrim(coalesce(p_body, ''))) not between 1 and 1000 then raise exception 'Write a note of up to 1,000 letters.' using errcode = 'P0001'; end if;
  insert into console.notes (user_id, by_id, by_name, body) values (p_user, auth.uid(), who, btrim(p_body));
end $$;

create or replace function public.console_edit_person(p_user uuid, p_name text, p_campus text, p_role text) returns void language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); p public.profiles;
begin
  select * into p from public.profiles where id = p_user for update;
  if p.id is null then raise exception 'That account no longer exists.' using errcode = 'P0001'; end if;
  if length(btrim(coalesce(p_name, ''))) not between 2 and 80 then raise exception 'Write a name.' using errcode = 'P0001'; end if;
  if p_role is distinct from p.role and (p.role in ('moderator', 'admin', 'super_admin') or p_role is null or p_role not in ('student', 'landlord', 'both', 'user')) then raise exception 'Use the Team page for this.' using errcode = '42501'; end if;
  perform set_config('plaza.logged', '1', true);
  update public.profiles set full_name = btrim(p_name), campus_id = p_campus, role = p_role where id = p_user;
  perform console.log(who, 'Edited a person', btrim(p_name), 'User', p_campus, p_user, null, format('name %s → %s, campus %s → %s, type %s → %s', p.full_name, btrim(p_name), p.campus_id, p_campus, p.role, p_role));
end $$;

create or replace function public.console_decide_id(p_user uuid, p_ok boolean, p_reason text default null, p_seen timestamptz default null) returns void language plpgsql security definer set search_path = '' as $$
declare k text;
begin
  perform public.need_admin();
  if not p_ok then perform console.reason(p_reason); end if;
  perform set_config('plaza.logged', '1', true);
  perform public.admin_set_kyc_status(p_user, case when p_ok then 'verified' else 'rejected' end, p_reason, p_seen);
  select kind into k from public.user_kyc where user_id = p_user;
  if p_ok then insert into public.user_achievements (user_id, badge_id) values (p_user, case when k = 'host' then 'verified_vendor' else 'verified_student' end) on conflict do nothing;
  else delete from public.user_achievements where user_id = p_user and badge_id in ('verified_student', 'verified_vendor'); end if;
end $$;

-- The clean copy is made by process-academic-material first; this shows it to students. p_made null: refuse and remove it.
create or replace function public.console_decide_paper(p_id uuid, p_made jsonb, p_reason text default null) returns void language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); m public.academic_materials; name text; note text;
begin
  select * into m from public.academic_materials where id = p_id for update;
  if m.id is null or m.is_verified then raise exception 'Someone already decided about this paper.' using errcode = 'P0001'; end if;
  name := concat_ws(' ', m.course_code, m.course_title);
  if p_made is null then
    note := console.reason(p_reason);
    delete from public.academic_materials where id = p_id;
    perform public.plaza_notify(m.uploader_id, 'system', name || ' wasn''t added', note, '{}');
  else
    update public.academic_materials set is_verified = true, course_code = coalesce(upper(btrim(p_made ->> 'course_code')), course_code), course_title = coalesce(p_made ->> 'course_title', course_title), session_year = coalesce(p_made ->> 'session_year', session_year),
      level = coalesce(p_made ->> 'level', level), semester = coalesce(p_made ->> 'semester', semester), file_url = coalesce(p_made ->> 'file_url', file_url), file_format = coalesce(p_made ->> 'file_format', file_format), file_size = coalesce(p_made ->> 'file_size', file_size),
      file_hash = coalesce(p_made ->> 'file_hash', file_hash), content_text = coalesce(p_made ->> 'content_text', content_text), paper = coalesce(nullif(p_made -> 'paper', 'null'), paper), has_watermark = has_watermark or p_made ? 'file_url' where id = p_id;
    perform public.plaza_notify(m.uploader_id, 'system', name || ' is in the library', 'Thanks for sharing it. Students can read it now.', jsonb_build_object('route', '/study/' || p_id));
  end if;
  perform console.log(who, case when p_made is null then 'Refused a paper' else 'Approved a paper' end, name, 'Content', m.campus_id, m.uploader_id, p_id, note);
end $$;

-- Chats: only of people someone reported, with a reason, and always logged
create or replace function public.console_chats(p_user uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.need_admin();
  if not exists (select 1 from public.reports r where r.owner_id = p_user) then raise exception 'Nobody has reported this person, so their chats stay private.' using errcode = '42501'; end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('id', c.id, 'with', p.full_name, 'at', c.last_message_at) order by c.last_message_at desc nulls last), '[]')
    from (select * from public.conversations c0 where p_user in (c0.participant_1, c0.participant_2) order by c0.last_message_at desc nulls last limit 50) c left join public.profiles p on p.id = case when c.participant_1 = p_user then c.participant_2 else c.participant_1 end);
end $$;
create or replace function public.console_read_chat(p_chat uuid, p_user uuid, p_reason text) returns jsonb language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); c public.conversations; name text;
begin
  select * into c from public.conversations where id = p_chat and p_user in (participant_1, participant_2);
  if c.id is null then raise exception 'We can''t find that chat.' using errcode = 'P0001'; end if;
  if not exists (select 1 from public.reports r where r.owner_id = p_user) then raise exception 'Nobody has reported this person, so their chats stay private.' using errcode = '42501'; end if;
  if length(btrim(coalesce(p_reason, ''))) < 10 then raise exception 'Say why you need to read this chat.' using errcode = 'P0001'; end if;
  select full_name into name from public.profiles where id = p_user;
  perform console.log(who, 'Read a private chat', coalesce(name, 'Someone'), 'User', null, p_user, p_chat, left(btrim(p_reason), 300));
  return (select coalesce(jsonb_agg(jsonb_build_object('mine', m.sender_id = p_user, 'text', m.content, 'file', m.media_type, 'at', m.created_at) order by m.created_at), '[]') from (select * from public.messages m0 where m0.conversation_id = p_chat order by m0.created_at desc limit 200) m);
end $$;

-- Messages to people. p_expected: how many the admin was told it would reach.
create or replace function console.audience(p_campus text, p_who text) returns setof uuid language sql stable security definer set search_path = '' as $$
  select p.id from public.profiles p where not coalesce(p.is_suspended, false) and p.notifications_enabled is distinct from false and (p_campus is null or p.campus_id = p_campus)
    and case p_who when 'everyone' then true when 'verified' then coalesce(p.is_verified, false) when 'unverified' then not coalesce(p.is_verified, false) when 'hosts' then p.role in ('landlord', 'both') when 'students' then p.role in ('student', 'both') when 'staff' then p.role in ('moderator', 'admin', 'super_admin') else false end
$$;
create or replace function public.console_audience(p_campus text, p_who text) returns int language plpgsql stable security definer set search_path = '' as $$ begin perform public.need_admin(); return (select count(*) from console.audience(p_campus, p_who)); end $$;
create or replace function public.console_send(p_campus text, p_who text, p_user uuid, p_title text, p_body text, p_route text, p_expected int) returns int language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); n int; route text := nullif(btrim(p_route), '');
begin
  if length(btrim(coalesce(p_title, ''))) not between 3 and 80 then raise exception 'The title needs 3 to 80 letters.' using errcode = 'P0001'; end if;
  if length(btrim(coalesce(p_body, ''))) not between 3 and 280 then raise exception 'The message needs 3 to 280 letters.' using errcode = 'P0001'; end if;
  if route is not null and route !~ '^/[a-z0-9/_-]*$' then raise exception 'Choose where the message opens.' using errcode = 'P0001'; end if;
  perform pg_advisory_xact_lock(hashtext('console_send'));
  if p_user is null and exists (select 1 from public.admin_audit_logs l where l.action = 'Sent a message' and l.target = btrim(p_title) and l.created_at > now() - interval '10 minutes') then raise exception 'You just sent this one.' using errcode = 'P0001'; end if;
  if p_user is null then select count(*) into n from console.audience(p_campus, p_who); if n > p_expected * 1.1 + 5 then raise exception 'This would now reach % people. Check again.', n using errcode = 'P0001'; end if; end if;
  insert into public.notifications (user_id, type, title, body, data) select u, 'system', btrim(p_title), btrim(p_body), case when route is null then '{}' else jsonb_build_object('route', route) end
    from (select console.audience(p_campus, p_who) u where p_user is null union all select p.id from public.profiles p where p.id = p_user) z;
  get diagnostics n = row_count;
  perform console.log(who, case when p_user is null then 'Sent a message' else 'Messaged a person' end, btrim(p_title), 'Content', p_campus, p_user, null, format('%s, %s people: %s', coalesce(p_who, 'one person'), n, btrim(p_body)));
  return n;
end $$;

create or replace function public.console_campus(p_id text, p_open boolean) returns void language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); n text;
begin
  update public.campuses set is_active = p_open where id = p_id and is_active is distinct from p_open returning coalesce(short_name, name) into n;
  if n is null then return; end if;
  if not p_open and not exists (select 1 from public.campuses where is_active) then raise exception 'At least one campus has to stay open.' using errcode = 'P0001'; end if;
  perform console.log(who, case when p_open then 'Opened a campus' else 'Closed a campus' end, n, 'Content', p_id);
end $$;
create or replace function public.console_add_campus(p_name text, p_short text, p_city text, p_state text, p_lat float8, p_lng float8) returns void language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); key text := btrim(regexp_replace(lower(coalesce(p_short, '')), '[^a-z0-9]+', '-', 'g'), '-');
begin
  if length(btrim(coalesce(p_name, ''))) < 5 or length(key) < 2 or length(btrim(coalesce(p_city, ''))) < 2 or length(btrim(coalesce(p_state, ''))) < 2 then raise exception 'Fill in the name, short name, city and state.' using errcode = 'P0001'; end if;
  if p_lat is null or p_lng is null or p_lat not between 4 and 14 or p_lng not between 2 and 15 then raise exception 'That place isn''t in Nigeria.' using errcode = 'P0001'; end if;
  if exists (select 1 from public.campuses where id = key) then raise exception 'That campus is already here.' using errcode = 'P0001'; end if;
  insert into public.campuses (id, name, short_name, code, city, state, latitude, longitude, is_active) values (key, btrim(p_name), btrim(p_short), btrim(p_short), btrim(p_city), btrim(p_state), p_lat, p_lng, false);
  perform console.log(who, 'Added a campus', btrim(p_name), 'Content', key);
end $$;

-- Team: only the super admin
create or replace function public.console_role(p_user uuid, p_role text) returns void language plpgsql security definer set search_path = '' as $$
declare who text := console.need_super(); p public.profiles;
begin
  if p_role is not null and p_role not in ('moderator', 'admin') then raise exception 'Choose moderator or admin.' using errcode = 'P0001'; end if;
  select * into p from public.profiles where id = p_user for update;
  if p.id is null then raise exception 'That account no longer exists.' using errcode = 'P0001'; end if;
  if p.id = auth.uid() or p.role = 'super_admin' then raise exception 'The super admin can''t be changed here.' using errcode = '42501'; end if;
  if p.is_suspended then raise exception 'This account is suspended.' using errcode = 'P0001'; end if;
  perform set_config('plaza.logged', '1', true);
  update public.profiles set role = coalesce(p_role, 'student'), is_admin = coalesce(p_role = 'admin', false), user_type = case when user_type in ('moderator', 'admin', 'super_admin') then 'student' else user_type end where id = p_user;
  if p_role is null then delete from auth.sessions where user_id = p_user; end if;
  perform console.log(who, case when p_role is null then 'Removed from the team' else 'Made ' || case p_role when 'admin' then 'an admin' else 'a moderator' end end, coalesce(p.full_name, 'Someone'), 'User', p.campus_id, p_user);
end $$;
create or replace function public.console_reset_two_step(p_user uuid) returns void language plpgsql security definer set search_path = '' as $$
declare who text := console.need_super(); n text;
begin
  if p_user = auth.uid() then raise exception 'You can''t reset your own.' using errcode = '42501'; end if;
  select full_name into n from public.profiles where id = p_user and role in ('moderator', 'admin');
  if not found then raise exception 'They aren''t on the team.' using errcode = 'P0001'; end if;
  delete from auth.mfa_factors where user_id = p_user;
  delete from auth.sessions where user_id = p_user;
  perform console.log(who, 'Reset a sign-in code', coalesce(n, 'Someone'), 'User', null, p_user);
end $$;
create or replace function public.console_two_step_for_all(p_on boolean) returns void language plpgsql security definer set search_path = '' as $$
declare who text := console.need_super();
begin
  if p_on and coalesce(auth.jwt() ->> 'aal', '') <> 'aal2' then raise exception 'Set up your own authenticator app first.' using errcode = 'P0001'; end if;
  update console.settings set two_step_for_all = p_on;
  perform console.log(who, case when p_on then 'Made sign-in codes required' else 'Made sign-in codes optional' end, 'Whole team', 'User');
end $$;

create or replace function public.console_ambassador(p_user uuid, p_code text, p_percent numeric, p_status text) returns void language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); p public.profiles; code text := upper(btrim(coalesce(p_code, '')));
begin
  select * into p from public.profiles where id = p_user;
  if p.id is null then raise exception 'That account no longer exists.' using errcode = 'P0001'; end if;
  if code !~ '^[A-Z0-9-]{3,20}$' then raise exception 'The code needs 3 to 20 letters or numbers.' using errcode = 'P0001'; end if;
  if p_percent is null or p_percent not between 0 and 50 then raise exception 'The share must be between 0 and 50 percent.' using errcode = 'P0001'; end if;
  if p_status is null or p_status not in ('active', 'suspended', 'revoked') then raise exception 'Choose a status.' using errcode = 'P0001'; end if;
  if exists (select 1 from public.campus_ambassadors b where upper(b.referral_code) = code and b.user_id <> p_user) then raise exception 'Someone else has that code.' using errcode = 'P0001'; end if;
  update public.campus_ambassadors set referral_code = code, commission_rate = round(p_percent / 100, 3), status = p_status where user_id = p_user;
  if not found then insert into public.campus_ambassadors (user_id, campus_id, referral_code, commission_rate, status) values (p_user, coalesce(p.campus_id, 'fulafia'), code, round(p_percent / 100, 3), p_status); end if;
  perform console.log(who, 'Changed an ambassador', coalesce(p.full_name, 'Someone'), 'User', p.campus_id, p_user, null, format('%s, %s%%, %s', code, p_percent, p_status));
end $$;

do $$ declare f record; begin
  for f in select p.oid::regprocedure::text s, n.nspname from pg_proc p join pg_namespace n on n.oid = p.pronamespace where n.nspname = 'console' or (n.nspname = 'public' and p.proname like 'console\_%') loop
    execute format('revoke all on function %s from public, anon, authenticated', f.s);
    if f.nspname = 'public' then execute format('grant execute on function %s to authenticated', f.s); end if;
  end loop;
end $$;
revoke all on all tables in schema console from public, anon, authenticated;
revoke all on function public.second_step_ok(), public.guard_staff_rows() from public, anon;
grant execute on function public.second_step_ok() to authenticated;
notify pgrst, 'reload schema';
