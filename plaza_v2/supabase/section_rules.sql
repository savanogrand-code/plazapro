-- Sections: an admin decides, for each campus, which parts of Plaza are open, who sees them, who can post and what posting costs.
-- Run once as supabase_admin, after create_rules.sql and kyc_rules.sql (safe to run more than once: settings already changed are kept).
--   Market, roommates: everyone.  Housing: verified hosts only.  Events, services: pay to post, even a free event.  Food: approved kitchens only.
--   1. Closes two holes: any signed-in person could edit any kitchen (also its WhatsApp number), and add dishes to someone else's kitchen.
--   2. Events and services can't be posted until an admin sets a posting fee (0 means free).
--   3. Kitchens without an owner go to "waiting for approval", so an admin decides on them like on any other.
-- Turning a section off hides its posts and deletes nothing. Owners, buyers, ticket holders and admins still see their own.
-- Undo: drop triggers guard_section, guard_post on the services/food tables and the "Section open" policies. Don't put the old kitchen rule back.

-- ── Settings ────────────────────────────────────────────
create table if not exists public.sections (
  campus_id text not null references public.campuses(id) on delete cascade,
  section text not null check (section in ('market', 'housing', 'roommates', 'events', 'services', 'food')),
  status text not null default 'on' check (status in ('on', 'soon', 'testers', 'off')),
  who_see text not null default 'everyone' check (who_see in ('everyone', 'signed_in', 'students', 'verified', 'chosen')),
  who_post text not null default 'everyone' check (who_post in ('everyone', 'students', 'verified', 'hosts', 'chosen', 'admins')),
  approval text not null default 'none' check (approval in ('none', 'first', 'every')),
  daily_limit int check (daily_limit between 1 and 100),
  fee int check (fee between 0 and 1000000),
  updated_at timestamptz not null default now(),
  primary key (campus_id, section),
  check (fee is null or section in ('events', 'services')),
  check (section <> 'food' or approval = 'every')
);
-- allow: sees and posts even when others can't yet. block: can't post there.
create table if not exists public.section_people (
  user_id uuid not null references public.profiles(id) on delete cascade,
  section text not null check (section in ('market', 'housing', 'roommates', 'events', 'services', 'food')),
  access text not null check (access in ('allow', 'block')),
  created_at timestamptz not null default now(),
  primary key (user_id, section)
);
-- One row for each time someone starts to pay for a post. Only the server writes here.
create table if not exists public.posting_fees (
  reference text primary key,
  user_id uuid not null,
  section text not null,
  post_id uuid not null,
  amount int not null check (amount > 0),
  status text not null default 'pending' check (status in ('pending', 'paid', 'extra')), -- extra: paid, but the post was already paid for or is gone
  created_at timestamptz not null default now(),
  paid_at timestamptz
);
create index if not exists posting_fees_post on public.posting_fees (post_id);

alter table public.sections enable row level security;
alter table public.section_people enable row level security;
alter table public.posting_fees enable row level security;
revoke all on public.sections, public.section_people, public.posting_fees from public, anon, authenticated;
grant select on public.sections, public.section_people, public.posting_fees to authenticated;
drop policy if exists "Admins read" on public.sections;
create policy "Admins read" on public.sections for select to authenticated using (public.is_admin());
drop policy if exists "Admins read" on public.section_people;
create policy "Admins read" on public.section_people for select to authenticated using (public.is_admin());
drop policy if exists "Own fees and admins" on public.posting_fees;
create policy "Own fees and admins" on public.posting_fees for select to authenticated using (user_id = auth.uid() or public.is_admin());

create or replace function public.add_campus_sections() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.sections (campus_id, section, status, who_post, approval) values
    (new.id, 'market', 'on', 'everyone', 'none'), (new.id, 'housing', 'on', 'hosts', 'none'), (new.id, 'roommates', 'on', 'everyone', 'none'),
    (new.id, 'events', 'on', 'everyone', 'none'), (new.id, 'services', 'on', 'everyone', 'none'), (new.id, 'food', 'soon', 'everyone', 'every')
  on conflict do nothing;
  return new;
end $$;
drop trigger if exists add_sections on public.campuses;
create trigger add_sections after insert on public.campuses for each row execute function public.add_campus_sections();
insert into public.sections (campus_id, section, status, who_post, approval)
  select c.id, v.* from public.campuses c, (values ('market', 'on', 'everyone', 'none'), ('housing', 'on', 'hosts', 'none'), ('roommates', 'on', 'everyone', 'none'),
    ('events', 'on', 'everyone', 'none'), ('services', 'on', 'everyone', 'none'), ('food', 'soon', 'everyone', 'every')) v
  on conflict do nothing;

-- ── Columns ─────────────────────────────────────────────
do $$
declare c record;
begin
  if not exists (select 1 from information_schema.columns where table_schema = 'public' and table_name = 'kitchen_chefs' and column_name = 'status') then
    alter table public.kitchen_chefs add column status text not null default 'pending_approval'
      check (status in ('pending_approval', 'active', 'rejected', 'archived'));
    update public.kitchen_chefs set status = 'active' where user_id is not null;
  end if;
  -- New words in the lists of allowed values
  for c in select conrelid::regclass t, conname, pg_get_constraintdef(oid) d from pg_constraint
            where contype = 'c' and conrelid in ('public.listings'::regclass, 'public.marketplace_listings'::regclass)
              and pg_get_constraintdef(oid) ~ '\(status = ANY' and pg_get_constraintdef(oid) !~ 'pending_approval' loop
    execute format('alter table %s drop constraint %I, add constraint %I %s', c.t, c.conname, c.conname, replace(c.d, 'ARRAY[', 'ARRAY[''pending_approval''::text, '));
  end loop;
  for c in select conrelid::regclass t, conname, pg_get_constraintdef(oid) d from pg_constraint
            where contype = 'c' and conrelid = 'public.transactions'::regclass and pg_get_constraintdef(oid) ~ '\(type = ANY' and pg_get_constraintdef(oid) !~ 'posting_fee' loop
    execute format('alter table %s drop constraint %I, add constraint %I %s', c.t, c.conname, c.conname, replace(c.d, 'ARRAY[', 'ARRAY[''posting_fee''::text, '));
  end loop;
end $$;

-- ── Who may do what ─────────────────────────────────────
create or replace function public.section_name(s text) returns text language sql immutable set search_path = '' as $$
  select case s when 'market' then 'The market' when 'housing' then 'Housing' when 'roommates' then 'Roommates' when 'events' then 'Events' when 'services' then 'Services' else 'Food' end
$$;

create or replace function public.is_verified_host(p uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.user_kyc k join public.profiles p2 on p2.id = k.user_id
    where k.user_id = p and k.kind = 'host' and k.status in ('approved', 'verified') and p2.is_verified)
$$;

create or replace function public.in_section_group(g text, p uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select case g when 'everyone' then true when 'signed_in' then p is not null
    when 'students' then exists (select 1 from public.profiles where id = p and role = 'student')
    when 'verified' then exists (select 1 from public.profiles where id = p and is_verified)
    when 'hosts' then public.is_verified_host(p) else false end
$$;

create or replace function public.can_see_section(r public.sections) returns boolean language sql stable security definer set search_path = '' as $$
  select coalesce(public.is_admin(), false) or (r.status <> 'off' and (
    (r.status = 'on' and public.in_section_group(r.who_see, auth.uid()))
    or exists (select 1 from public.section_people where user_id = auth.uid() and section = r.section and access = 'allow')))
$$;

-- The campuses where the person asking can see a section. One call for a whole list of posts, not one for each.
create or replace function public.visible_campuses(p_section text) returns setof text language sql stable security definer set search_path = '' as $$
  select r.campus_id from public.sections r where r.section = p_section and public.can_see_section(r)
$$;

create or replace function public.section_posts(p_section text, p_user uuid, since timestamptz, live_only boolean) returns bigint language sql volatile security definer set search_path = '' as $$
  select count(*) from (
    select status, created_at from public.marketplace_listings where p_section = 'market' and seller_id = p_user
    union all select status, created_at from public.listings where p_section = 'housing' and owner_id = p_user
    union all select status, created_at from public.roommate_requests where p_section = 'roommates' and user_id = p_user
    union all select status, created_at from public.campus_events where p_section = 'events' and organizer_id = p_user
    union all select status, created_at from public.campus_services where p_section = 'services' and provider_id = p_user) x
  where x.created_at > since and not (live_only and x.status in ('awaiting_payment', 'pending_approval', 'rejected', 'delisted'))
$$;

-- Why the person asking can't post here, or no row when they can
create or replace function public.posting_problem(p_section text, p_campus text, again boolean default false, out hint text, out message text)
language plpgsql volatile security definer set search_path = '' as $$
declare r public.sections; mine text; me uuid := auth.uid();
begin
  if me is null then hint := 'sign_in'; message := 'Sign in to post.'; return; end if;
  if public.is_admin() then return; end if;
  select * into r from public.sections where campus_id = p_campus and section = p_section;
  select access into mine from public.section_people where user_id = me and section = p_section;
  if r.section is null or r.status = 'off' then
    hint := 'section_off'; message := public.section_name(p_section) || ' isn''t open on your campus right now.';
  elsif mine = 'block' then
    hint := 'section_blocked'; message := 'You can''t post here. Contact support if you think that''s wrong.';
  elsif mine is null and (r.status = 'testers' or (r.status = 'soon' and p_section <> 'food')) then -- kitchens can register before food opens
    hint := 'section_soon'; message := public.section_name(p_section) || ' is coming soon to your campus.';
  elsif mine is null and not public.in_section_group(r.who_post, me) then
    hint := 'need_' || r.who_post;
    message := case r.who_post when 'hosts' then 'Only verified hosts and landlords can post here. Get verified as a host first.'
      when 'verified' then 'Only verified people can post here. Verify your account first.'
      when 'students' then 'Only students can post here.' else 'Posting here isn''t open to everyone yet.' end;
  elsif again then return; -- putting an old post back needs no new fee
  elsif p_section in ('events', 'services') and r.fee is null then
    hint := 'fee_not_set'; message := 'Posting here isn''t open yet. Please check back soon.';
  elsif r.daily_limit is not null and p_section <> 'food' and public.section_posts(p_section, me, now() - interval '1 day', false) >= r.daily_limit then
    hint := 'post_limit'; message := format('You''ve reached today''s limit of %s here. Try again tomorrow.', r.daily_limit);
  end if;
end $$;

-- What the apps ask when they open
create or replace function public.my_sections(p_campus text)
returns table (section text, status text, can_see boolean, can_post boolean, hint text, message text, fee int, approval text)
language sql volatile security definer set search_path = '' as $$
  select r.section, r.status, public.can_see_section(r), x.hint is null, x.hint, x.message, r.fee, r.approval
  from public.sections r, lateral public.posting_problem(r.section, r.campus_id) x where r.campus_id = p_campus
$$;

-- ── Posts ───────────────────────────────────────────────
-- Runs after guard_post (triggers go by name). Posts by the server and by the functions below arrive as another role and pass.
create or replace function public.guard_section() returns trigger language plpgsql set search_path = '' as $$
declare
  s text := tg_argv[0];
  owner_id uuid := (to_jsonb(new) ->> tg_argv[1])::uuid;
  r record; rule record;
begin
  if current_user not in ('authenticated', 'anon') or public.is_admin() then return new; end if;
  new.campus_id := coalesce(new.campus_id, 'fulafia'); -- as check_campus_open does
  if tg_op = 'INSERT' then
    select * into r from public.posting_problem(s, new.campus_id);
    if r.hint is not null then raise exception '%', r.message using errcode = 'P0001', hint = r.hint; end if;
    select * into rule from public.my_section_rule(s, new.campus_id);
    if coalesce(rule.fee, 0) > 0 then
      if new.status is distinct from 'awaiting_payment' then -- an app from before the fee can't take the payment
        raise exception 'Posting here costs ₦%. Update your Plaza app to pay and post.', rule.fee using errcode = 'P0001', hint = 'pay_to_post';
      end if;
    elsif new.status in ('awaiting_payment', 'pending_approval') or rule.waits or s = 'food' then
      new.status := case when rule.waits or s = 'food' or (s = 'events' and not (to_jsonb(new) ->> 'is_free')::boolean) then 'pending_approval' else 'active' end;
    end if;
    if rule.waits and new.status not in ('awaiting_payment', 'pending_approval') then new.status := 'pending_approval'; end if;
    return new;
  end if;

  if old.status in ('awaiting_payment', 'pending_approval') or (new.status = 'awaiting_payment' and old.status <> new.status) then
    new.status := old.status; -- only a payment or an admin moves it on
  end if;
  if owner_id = auth.uid() and (new.campus_id is distinct from old.campus_id or (new.status = 'active' and old.status <> 'active')) then
    select * into r from public.posting_problem(s, new.campus_id, true);
    if r.hint is not null then raise exception '%', r.message using errcode = 'P0001', hint = r.hint; end if;
  end if;
  return new;
end $$;

create or replace function public.my_section_rule(p_section text, p_campus text, out fee int, out waits boolean)
language sql volatile security definer set search_path = '' as $$
  select r.fee, r.approval = 'every' or (r.approval = 'first' and public.section_posts(p_section, auth.uid(), '-infinity', true) = 0)
  from public.sections r where r.section = p_section and r.campus_id = p_campus
$$;

create or replace function public.guard_service_post() returns trigger language plpgsql set search_path = '' as $$
declare me record; pics text[];
begin
  if current_user not in ('authenticated', 'anon') or public.is_admin() then return new; end if;
  if tg_op = 'INSERT' then
    select * into me from public.check_poster();
    new.provider_name := coalesce(nullif(me.full_name, ''), 'Plaza member');
    new.provider_avatar := me.avatar_url; new.is_provider_verified := me.is_verified;
    new.rating := 0; new.review_count := 0; new.created_at := now();
    if new.status is distinct from 'awaiting_payment' then new.status := 'active'; end if;
  else
    new.provider_id := old.provider_id; new.is_provider_verified := old.is_provider_verified; new.rating := old.rating;
    new.review_count := old.review_count; new.created_at := old.created_at;
    if old.status in ('rejected', 'delisted') and new.status <> old.status then
      raise exception 'Our team took this down, so it can''t be put back. Contact support if you think that''s wrong.' using errcode = 'P0001', hint = 'post_removed';
    end if;
  end if;
  if length(btrim(new.title)) not between 3 and 120 then raise exception 'Give it a clear title.' using errcode = 'P0001', hint = 'post_title'; end if;
  if length(new.description) > 5000 then raise exception 'That description is too long.' using errcode = 'P0001', hint = 'post_description'; end if;
  if new.starting_price not between 1 and 1000000000 then raise exception 'Enter a price above zero.' using errcode = 'P0001', hint = 'post_price'; end if;
  if tg_op = 'INSERT' and length(regexp_replace(coalesce(nullif(new.whatsapp, '2348000000000'), nullif(new.phone, '08000000000'), ''), '\D', '', 'g')) < 10 then
    raise exception 'Add a phone or WhatsApp number people can reach you on.' using errcode = 'P0001', hint = 'post_phone';
  end if;
  -- The Android app's stock picture is on unsplash.com
  select coalesce(array_agg(p), '{}') into pics from unnest(new.portfolio_photos) p where p is null or p not like 'https://images.unsplash.com/%';
  perform public.check_media(pics, case when tg_op = 'UPDATE' then old.portfolio_photos end);
  return new;
end $$;

create or replace function public.guard_kitchen() returns trigger language plpgsql set search_path = '' as $$
declare pics text[];
begin
  if current_user not in ('authenticated', 'anon') or public.is_admin() then return new; end if;
  perform public.check_poster();
  if tg_op = 'INSERT' then
    new.user_id := auth.uid(); new.status := 'pending_approval'; new.created_at := now();
    new.rating := 0; new.reviews_count := 0; new.total_orders := 0;
    if exists (select 1 from public.kitchen_chefs where user_id = new.user_id and campus_id = new.campus_id) then
      raise exception 'You already have a kitchen on this campus.' using errcode = 'P0001', hint = 'kitchen_exists';
    end if;
  else
    new.user_id := old.user_id; new.campus_id := old.campus_id; new.created_at := old.created_at;
    new.rating := old.rating; new.reviews_count := old.reviews_count; new.total_orders := old.total_orders;
    new.status := case old.status when 'rejected' then 'pending_approval' else old.status end; -- changing it asks again
    if new.name is distinct from old.name and new.kitchen_name is not distinct from old.kitchen_name then new.kitchen_name := new.name; end if;
  end if;
  if length(btrim(coalesce(new.name, ''))) not between 3 and 80 then raise exception 'Give your kitchen a name.' using errcode = 'P0001', hint = 'post_title'; end if;
  if length(regexp_replace(coalesce(new.whatsapp_number, ''), '\D', '', 'g')) not between 10 and 15 then
    raise exception 'Add the WhatsApp number that takes orders.' using errcode = 'P0001', hint = 'post_phone';
  end if;
  if new.delivery_fee not between 0 and 100000 or length(new.bio) > 2000 then raise exception 'Check the delivery fee and the description.' using errcode = 'P0001', hint = 'post_price'; end if;
  pics := array_remove(array[new.avatar_url, new.banner_url, new.logo_url], null);
  perform public.check_media(array_remove(pics, ''), case when tg_op = 'UPDATE' then array[old.avatar_url, old.banner_url, old.logo_url] end);
  return new;
end $$;

create or replace function public.guard_dish() returns trigger language plpgsql set search_path = '' as $$
begin
  if current_user not in ('authenticated', 'anon') or public.is_admin() then return new; end if;
  if tg_op = 'UPDATE' then new.kitchen_id := old.kitchen_id; new.created_at := old.created_at; end if;
  new.vendor_id := new.kitchen_id;
  select name, coalesce(lodge_name, '') into new.kitchen_name, new.lodge_location from public.kitchen_chefs where id = new.kitchen_id and user_id = auth.uid();
  if not found then raise exception 'You can only change your own menu.' using errcode = '42501'; end if;
  if length(btrim(new.name)) not between 2 and 120 then raise exception 'Give the dish a name.' using errcode = 'P0001', hint = 'post_title'; end if;
  new.title := new.name;
  if new.price not between 1 and 1000000 then raise exception 'Enter a price above zero.' using errcode = 'P0001', hint = 'post_price'; end if;
  if tg_op = 'INSERT' and (select count(*) from public.food_items where kitchen_id = new.kitchen_id) >= 100 then
    raise exception 'A menu can have up to 100 dishes.' using errcode = 'P0001', hint = 'post_limit';
  end if;
  if new.photo_url <> '' then perform public.check_media(array[new.photo_url], case when tg_op = 'UPDATE' then array[old.photo_url] end); end if;
  return new;
end $$;

do $$
declare r record;
begin
  for r in select * from (values ('listings', 'housing', 'owner_id'), ('marketplace_listings', 'market', 'seller_id'), ('roommate_requests', 'roommates', 'user_id'),
      ('campus_events', 'events', 'organizer_id'), ('campus_services', 'services', 'provider_id'), ('kitchen_chefs', 'food', 'user_id')) v(t, s, o) loop
    execute format('drop trigger if exists guard_section on public.%I', r.t);
    execute format('create trigger guard_section before insert or update on public.%I for each row execute function public.guard_section(%L, %L)', r.t, r.s, r.o);
  end loop;
end $$;
drop trigger if exists guard_post on public.campus_services;
create trigger guard_post before insert or update on public.campus_services for each row execute function public.guard_service_post();
drop trigger if exists guard_post on public.kitchen_chefs;
create trigger guard_post before insert or update on public.kitchen_chefs for each row execute function public.guard_kitchen();
drop trigger if exists zz_guard_dish on public.food_items; -- after the one that copies kitchen_id and vendor_id
create trigger zz_guard_dish before insert or update on public.food_items for each row execute function public.guard_dish();
drop trigger if exists trg_check_campus_open on public.campus_services;
create trigger trg_check_campus_open before insert or update on public.campus_services for each row execute function public.check_campus_open();
drop trigger if exists trg_check_campus_open on public.kitchen_chefs;
create trigger trg_check_campus_open before insert or update on public.kitchen_chefs for each row execute function public.check_campus_open();

-- ── Who sees posts ──────────────────────────────────────
-- Restrictive: on top of the rules already there. "(select …)" runs once for the whole query.
drop policy if exists "Section open" on public.listings;
create policy "Section open" on public.listings as restrictive for select using (campus_id in (select public.visible_campuses('housing'))
  or auth.uid() in (owner_id, tenant_id) or (select public.is_admin()));
drop policy if exists "Section open" on public.marketplace_listings;
create policy "Section open" on public.marketplace_listings as restrictive for select using (campus_id in (select public.visible_campuses('market'))
  or auth.uid() in (seller_id, buyer_id) or (select public.is_admin()));
drop policy if exists "Section open" on public.roommate_requests;
create policy "Section open" on public.roommate_requests as restrictive for select using ((status not in ('pending_approval', 'rejected') and campus_id in (select public.visible_campuses('roommates')))
  or auth.uid() = user_id or (select public.is_admin()));
drop policy if exists "Section open" on public.campus_events;
create policy "Section open" on public.campus_events as restrictive for select using (campus_id in (select public.visible_campuses('events'))
  or auth.uid() = organizer_id or (select public.is_admin()) or public.holds_ticket_for(id));
drop policy if exists "Section open" on public.campus_services;
create policy "Section open" on public.campus_services as restrictive for select using ((status = 'active' and campus_id in (select public.visible_campuses('services')))
  or auth.uid() = provider_id or (select public.is_admin()));
drop policy if exists "Section open" on public.kitchen_chefs;
create policy "Section open" on public.kitchen_chefs as restrictive for select using ((status = 'active' and campus_id in (select public.visible_campuses('food')))
  or auth.uid() = user_id or (select public.is_admin()));
drop policy if exists "Section open" on public.food_items;
create policy "Section open" on public.food_items as restrictive for select using (kitchen_id in (select id from public.kitchen_chefs)); -- only kitchens you can see

-- The two holes
drop policy if exists "Admins can update any chef" on public.kitchen_chefs;
create policy "Admins can update any chef" on public.kitchen_chefs for update to authenticated using (public.is_admin()) with check (public.is_admin());
drop policy if exists "Chefs manage own food items" on public.food_items;
create policy "Chefs manage own food items" on public.food_items for all using (
  exists (select 1 from public.kitchen_chefs k where k.id = food_items.kitchen_id and k.user_id = auth.uid()) or public.is_admin());
revoke insert, update, delete, truncate on public.campus_services, public.kitchen_chefs, public.food_items from anon;
revoke truncate on public.campus_services, public.kitchen_chefs, public.food_items from authenticated;

-- ── Paying to post (only the payment function calls these) ──
create or replace function public.start_posting_fee(p_user uuid, p_section text, p_post uuid, p_reference text, out amount int, out title text, out campus_id text)
language plpgsql security definer set search_path = '' as $$
declare state text;
begin
  if p_section = 'events' then
    select e.title, e.campus_id, e.status into title, campus_id, state from public.campus_events e where e.id = p_post and e.organizer_id = p_user;
  elsif p_section = 'services' then
    select s.title, s.campus_id, s.status into title, campus_id, state from public.campus_services s where s.id = p_post and s.provider_id = p_user;
  end if;
  if state is null then raise exception 'We can''t find that post.' using errcode = 'P0001'; end if;
  if state <> 'awaiting_payment' then raise exception 'That post is already paid for.' using errcode = 'P0001'; end if;
  select r.fee into amount from public.sections r where r.campus_id = start_posting_fee.campus_id and r.section = p_section and r.status <> 'off';
  if coalesce(amount, 0) <= 0 then raise exception 'Posting here isn''t open right now.' using errcode = 'P0001'; end if;
  insert into public.posting_fees (reference, user_id, section, post_id, amount) values (p_reference, p_user, p_section, p_post, amount);
end $$;

-- Paystack said this reference is paid. Calling it twice changes nothing the second time.
create or replace function public.confirm_posting_fee(p_reference text, p_amount numeric) returns text
language plpgsql security definer set search_path = '' as $$
declare f public.posting_fees; next text; e public.campus_events; s public.campus_services; name text; rule text;
begin
  select * into f from public.posting_fees where reference = p_reference for update;
  if f.reference is null then return 'unknown'; end if;
  if f.status <> 'pending' then return f.status; end if;
  if p_amount < f.amount then return 'short'; end if;
  if f.section = 'events' then
    select * into e from public.campus_events where id = f.post_id for update;
    select approval into rule from public.sections where campus_id = e.campus_id and section = 'events';
    if e.status = 'awaiting_payment' then
      next := case when not e.is_free or rule = 'every' or (rule = 'first' and public.section_posts('events', f.user_id, '-infinity', true) = 0) then 'pending_approval' else 'active' end;
      update public.campus_events set status = next, created_at = now() where id = e.id;
      name := e.title;
    end if;
  else
    select * into s from public.campus_services where id = f.post_id for update;
    select approval into rule from public.sections where campus_id = s.campus_id and section = 'services';
    if s.status = 'awaiting_payment' then
      next := case when rule = 'every' or (rule = 'first' and public.section_posts('services', f.user_id, '-infinity', true) = 0) then 'pending_approval' else 'active' end;
      update public.campus_services set status = next, created_at = now() where id = s.id;
      name := s.title;
    end if;
  end if;
  update public.posting_fees set status = case when next is null then 'extra' else 'paid' end, paid_at = now() where reference = f.reference;
  if next is not null then
    perform public.plaza_notify(f.user_id, 'system', case next when 'active' then 'Your post is live' else 'Payment received' end,
      case next when 'active' then format('We got your ₦%s. "%s" is live now.', f.amount, name) else format('We got your ₦%s. Our team will check "%s" before it goes live.', f.amount, name) end,
      jsonb_build_object('section', f.section, 'post_id', f.post_id));
  end if;
  return coalesce(next, 'extra');
end $$;

-- ── The admin page ──────────────────────────────────────
create or replace function public.need_admin() returns text language plpgsql stable security definer set search_path = '' as $$
declare n text;
begin
  select full_name into n from public.profiles where id = auth.uid() and role in ('admin', 'super_admin') and not coalesce(is_suspended, false);
  if not found then raise exception 'Only an admin can do that.' using errcode = '42501'; end if;
  return coalesce(n, 'Admin');
end $$;

-- p_campus null: every campus
create or replace function public.set_section(p_campus text, p_section text, p_status text, p_who_see text, p_who_post text, p_approval text, p_daily_limit int, p_fee int)
returns void language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); was public.sections;
begin
  for was in select * from public.sections where section = p_section and (p_campus is null or campus_id = p_campus) for update loop
    update public.sections set status = p_status, who_see = p_who_see, who_post = p_who_post, approval = case when p_section = 'food' then 'every' else p_approval end,
      daily_limit = p_daily_limit, fee = case when p_section in ('events', 'services') then p_fee end, updated_at = now() where campus_id = was.campus_id and section = p_section;
    insert into public.admin_audit_logs (admin_id, admin_name, action, target, category, campus_id, details)
      values (auth.uid(), who, 'Changed a section', public.section_name(p_section), 'Content', was.campus_id,
        format('status %s → %s, seen by %s → %s, posted by %s → %s, approval %s → %s, daily limit %s → %s, fee %s → %s', was.status, p_status, was.who_see, p_who_see,
          was.who_post, p_who_post, was.approval, p_approval, coalesce(was.daily_limit::text, 'none'), coalesce(p_daily_limit::text, 'none'), coalesce(was.fee::text, 'not set'), coalesce(p_fee::text, 'not set')));
  end loop;
  if not found then raise exception 'We can''t find that campus.' using errcode = '22023'; end if;
end $$;

-- p_access null: take the person off the list
create or replace function public.set_section_person(p_user uuid, p_section text, p_access text) returns void
language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); person record;
begin
  select full_name, campus_id into person from public.profiles where id = p_user;
  if not found then raise exception 'We can''t find that person.' using errcode = '22023'; end if;
  if p_access is null then
    delete from public.section_people where user_id = p_user and section = p_section;
  else
    insert into public.section_people (user_id, section, access) values (p_user, p_section, p_access)
      on conflict (user_id, section) do update set access = excluded.access;
  end if;
  insert into public.admin_audit_logs (admin_id, admin_name, action, target, category, campus_id, target_user_id, details)
    values (auth.uid(), who, case p_access when 'allow' then 'Allowed in a section' when 'block' then 'Blocked in a section' else 'Removed from a section list' end,
      coalesce(person.full_name, 'A person'), 'Users', coalesce(person.campus_id, 'fulafia'), p_user, public.section_name(p_section));
end $$;

create or replace function public.waiting_posts(p_campus text default null)
returns table (section text, id uuid, title text, owner_id uuid, owner_name text, owner_verified boolean, photo text, about text, campus_id text, created_at timestamptz, fee_paid int)
language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.need_admin();
  return query select x.s, x.i, x.t, x.o, p.full_name, coalesce(p.is_verified, false), x.ph, x.a, x.c, x.d,
      (select sum(f.amount)::int from public.posting_fees f where f.post_id = x.i and f.status = 'paid')
    from (
      select 'housing' s, l.id i, l.title t, l.owner_id o, l.photos[1] ph, l.description a, l.campus_id c, l.created_at d, l.status st from public.listings l
      union all select 'market', m.id, m.title, m.seller_id, m.photos[1], m.description, m.campus_id, m.created_at, m.status from public.marketplace_listings m
      union all select 'roommates', r.id, 'Roommate request, ' || r.preferred_location, r.user_id, r.photos[1], r.bio_note, r.campus_id, r.created_at, r.status from public.roommate_requests r
      union all select 'events', e.id, e.title, e.organizer_id, e.banner_url, concat_ws(' · ', e.venue, to_char(e.event_date at time zone 'Africa/Lagos', 'DD Mon YYYY HH24:MI'),
          case when e.is_free then 'Free entry' else 'Tickets ₦' || e.regular_price end, e.description), e.campus_id, e.created_at, e.status from public.campus_events e
      union all select 'services', v.id, v.title, v.provider_id, v.portfolio_photos[1], concat_ws(' · ', 'From ₦' || v.starting_price, v.phone, v.description), v.campus_id, v.created_at, v.status from public.campus_services v
      union all select 'food', k.id, k.name, k.user_id, coalesce(k.banner_url, k.avatar_url), concat_ws(' · ', k.specialty, k.lodge_name, 'WhatsApp ' || k.whatsapp_number, k.bio), k.campus_id, k.created_at, k.status from public.kitchen_chefs k) x
    left join public.profiles p on p.id = x.o
    where x.st = 'pending_approval' and (p_campus is null or x.c = p_campus) order by x.d;
end $$;

create or replace function public.review_post(p_section text, p_post uuid, p_approve boolean, p_reason text default null) returns void
language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); r record; next text := case when p_approve then 'active' else 'rejected' end;
  why text := nullif(left(btrim(coalesce(p_reason, '')), 500), '');
  t text; o text; n text;
begin
  select v.t, v.o, v.n into t, o, n from (values ('housing', 'listings', 'owner_id', 'title'), ('market', 'marketplace_listings', 'seller_id', 'title'), ('roommates', 'roommate_requests', 'user_id', 'preferred_location'),
    ('events', 'campus_events', 'organizer_id', 'title'), ('services', 'campus_services', 'provider_id', 'title'), ('food', 'kitchen_chefs', 'user_id', 'name')) v(s, t, o, n) where v.s = p_section;
  if t is null then raise exception 'We can''t find that section.' using errcode = '22023'; end if;
  if not p_approve and why is null then raise exception 'Say why, so they know what to change.' using errcode = '22023'; end if;
  execute format('update public.%I set status = $1 where id = $2 and status = ''pending_approval'' returning %I as owner_id, %I as name, campus_id', t, o, n) into r using next, p_post;
  if r is null then raise exception 'That post isn''t waiting any more. Refresh the list.' using errcode = '22023'; end if;
  insert into public.admin_audit_logs (admin_id, admin_name, action, target, category, campus_id, target_user_id, target_id, details)
    values (auth.uid(), who, case when p_approve then 'Approved a post' else 'Rejected a post' end, r.name, 'Content', coalesce(r.campus_id, 'fulafia'), r.owner_id, p_post, concat_ws(': ', public.section_name(p_section), why));
  if r.owner_id is not null then
    perform public.plaza_notify(r.owner_id, 'system', case when p_approve then 'You''re live on Plaza' else 'Your post wasn''t approved' end,
      case when p_approve then format('"%s" was approved. People can see it now.', r.name) else format('"%s" wasn''t approved: %s', r.name, why) end,
      jsonb_build_object('section', p_section, 'post_id', p_post));
  end if;
end $$;

-- ── Who can call what ───────────────────────────────────
revoke all on function public.add_campus_sections(), public.is_verified_host(uuid), public.in_section_group(text, uuid), public.can_see_section(public.sections), public.section_posts(text, uuid, timestamptz, boolean),
  public.need_admin(), public.start_posting_fee(uuid, text, uuid, text), public.confirm_posting_fee(text, numeric), public.posting_problem(text, text, boolean), public.my_section_rule(text, text),
  public.set_section(text, text, text, text, text, text, int, int), public.set_section_person(uuid, text, text), public.waiting_posts(text), public.review_post(text, uuid, boolean, text) from public, anon, authenticated;
grant execute on function public.visible_campuses(text), public.my_sections(text) to anon, authenticated;
grant execute on function public.posting_problem(text, text, boolean), public.my_section_rule(text, text), public.set_section(text, text, text, text, text, text, int, int),
  public.set_section_person(uuid, text, text), public.waiting_posts(text), public.review_post(text, uuid, boolean, text) to authenticated;
grant execute on function public.start_posting_fee(uuid, text, uuid, text), public.confirm_posting_fee(text, numeric) to service_role;

do $$
begin
  if exists (select 1 from pg_policies where schemaname = 'public' and tablename in ('kitchen_chefs', 'food_items') and concat(qual, with_check) ~* '\mor true\M') then
    raise exception 'A rule still lets anyone change kitchens. Nothing was changed.';
  end if;
  raise notice 'All applied.';
end $$;
