-- Boosts that work on every kind of post and end on time, prices an admin sets, Plaza's share of ticket sales,
-- and the list of organizers to pay out. Needs section_rules.sql and door_rules.sql first. Safe to run again.
--   bash apply_v2.sh paid_rules.sql      then install supabase/functions/paystack-checkout
-- No money moves here: an admin sends a payout from the bank, then records it.

-- ── Prices ──────────────────────────────────────────────
create table if not exists public.prices (
  campus_id text primary key references public.campuses(id) on delete cascade,
  boosts jsonb not null default '[{"days":3,"price":500},{"days":7,"price":1000},{"days":14,"price":1800}]', -- [] : no boosts sold
  ticket_percent numeric(4, 1) not null default 5 check (ticket_percent between 0 and 50), -- of each ticket sold, for events posted from now on
  updated_at timestamptz not null default now()
);
insert into public.prices (campus_id) select id from public.campuses on conflict do nothing;
create or replace function public.add_campus_prices() returns trigger language plpgsql security definer set search_path = '' as $$
begin insert into public.prices (campus_id) values (new.id) on conflict do nothing; return new; end $$;
drop trigger if exists add_prices on public.campuses;
create trigger add_prices after insert on public.campuses for each row execute function public.add_campus_prices();
alter table public.prices enable row level security;
revoke all on public.prices from public, anon, authenticated;
grant select on public.prices to anon, authenticated;
drop policy if exists "Everyone reads prices" on public.prices;
create policy "Everyone reads prices" on public.prices for select using (true);

-- p_campus null: every campus
create or replace function public.set_prices(p_campus text, p_boosts jsonb, p_ticket_percent numeric) returns void
language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); was public.prices; clean jsonb;
begin
  if p_ticket_percent is null or p_ticket_percent not between 0 and 50 then raise exception 'The ticket share must be between 0 and 50 percent.' using errcode = '22023'; end if;
  if jsonb_typeof(p_boosts) is distinct from 'array' or jsonb_array_length(p_boosts) > 6 then raise exception 'Set at most 6 boost prices.' using errcode = '22023'; end if;
  if exists (select 1 from jsonb_array_elements(p_boosts) b where coalesce(b ->> 'days', '') !~ '^\d{1,2}$' or coalesce(b ->> 'price', '') !~ '^\d{3,7}$'
      or (b ->> 'days')::int not between 1 and 90 or (b ->> 'price')::int not between 100 and 1000000) then
    raise exception 'Each boost needs 1 to 90 days and a price from ₦100.' using errcode = '22023';
  end if;
  if (select count(distinct (b ->> 'days')::int) <> count(*) from jsonb_array_elements(p_boosts) b) then raise exception 'Two boosts have the same number of days.' using errcode = '22023'; end if;
  select coalesce(jsonb_agg(jsonb_build_object('days', (b ->> 'days')::int, 'price', (b ->> 'price')::int) order by (b ->> 'days')::int), '[]') into clean from jsonb_array_elements(p_boosts) b;
  for was in select * from public.prices where p_campus is null or campus_id = p_campus for update loop
    update public.prices set boosts = clean, ticket_percent = p_ticket_percent, updated_at = now() where campus_id = was.campus_id;
    insert into public.admin_audit_logs (admin_id, admin_name, action, target, category, campus_id, details)
      values (auth.uid(), who, 'Changed prices', 'Boosts and ticket share', 'Content', was.campus_id, format('boosts %s → %s, ticket share %s%% → %s%%', was.boosts, clean, was.ticket_percent, p_ticket_percent));
  end loop;
  if not found then raise exception 'We can''t find that campus.' using errcode = '22023'; end if;
end $$;

-- ── Boosts ──────────────────────────────────────────────
alter table public.roommate_requests add column if not exists featured_until timestamptz, add column if not exists bumped_at timestamptz;
alter table public.campus_events add column if not exists featured_until timestamptz, add column if not exists bumped_at timestamptz,
  add column if not exists ticket_percent numeric(4, 1); -- Plaza's share, fixed when the event is posted. Empty (events from before): nothing
alter table public.campus_services add column if not exists featured_until timestamptz, add column if not exists bumped_at timestamptz;
alter table public.kitchen_chefs add column if not exists featured_until timestamptz, add column if not exists bumped_at timestamptz;

-- The apps sort by this: the newest running boost first, and nothing once it has ended. No clock job needed.
create or replace function public.boosted_at(p public.listings) returns timestamptz language sql stable as $$ select case when p.status = 'active' and p.featured_until > now() then p.bumped_at end $$;
create or replace function public.boosted_at(p public.marketplace_listings) returns timestamptz language sql stable as $$ select case when p.status = 'active' and p.featured_until > now() then p.bumped_at end $$;
create or replace function public.boosted_at(p public.roommate_requests) returns timestamptz language sql stable as $$ select case when p.status = 'active' and p.featured_until > now() then p.bumped_at end $$;
create or replace function public.boosted_at(p public.campus_events) returns timestamptz language sql stable as $$ select case when p.status = 'active' and p.featured_until > now() then p.bumped_at end $$;
create or replace function public.boosted_at(p public.campus_services) returns timestamptz language sql stable as $$ select case when p.status = 'active' and p.featured_until > now() then p.bumped_at end $$;
create or replace function public.boosted_at(p public.kitchen_chefs) returns timestamptz language sql stable as $$ select case when p.status = 'active' and p.featured_until > now() then p.bumped_at end $$;
grant execute on function public.boosted_at(public.listings), public.boosted_at(public.marketplace_listings), public.boosted_at(public.roommate_requests),
  public.boosted_at(public.campus_events), public.boosted_at(public.campus_services), public.boosted_at(public.kitchen_chefs) to anon, authenticated, service_role;

-- Older apps sort by is_featured, which stayed on for ever. Every new post switches off the ones that have ended.
create or replace function public.end_old_boosts() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  update public.listings set is_featured = false, is_boosted = false where (is_featured or is_boosted) and coalesce(featured_until, boost_expires_at, '-infinity') < now();
  update public.marketplace_listings set is_featured = false, is_boosted = false where (is_featured or is_boosted) and coalesce(featured_until, boost_expires_at, '-infinity') < now();
  return null;
end $$;
drop trigger if exists end_old_boosts on public.listings;
create trigger end_old_boosts after insert on public.listings for each statement execute function public.end_old_boosts();
drop trigger if exists end_old_boosts on public.marketplace_listings;
create trigger end_old_boosts after insert on public.marketplace_listings for each statement execute function public.end_old_boosts();

-- Nobody boosts their own post for free, or lowers Plaza's share. guard_post already does this for lodges and items.
create or replace function public.guard_boost() returns trigger language plpgsql set search_path = '' as $$
begin
  if current_user not in ('authenticated', 'anon') or public.is_admin() then return new; end if;
  if tg_op = 'INSERT' then new.featured_until := null; new.bumped_at := null;
  else new.featured_until := old.featured_until; new.bumped_at := old.bumped_at; end if;
  return new;
end $$;
do $$
declare t text;
begin
  foreach t in array array['roommate_requests', 'campus_events', 'campus_services', 'kitchen_chefs'] loop
    execute format('drop trigger if exists guard_boost on public.%I', t);
    execute format('create trigger guard_boost before insert or update on public.%I for each row execute function public.guard_boost()', t);
  end loop;
end $$;

create table if not exists public.boosts (
  reference text primary key,
  user_id uuid references public.profiles(id) on delete set null,
  section text not null check (section in ('market', 'housing', 'roommates', 'events', 'services', 'food')),
  post_id uuid not null,
  days int not null check (days between 1 and 90),
  amount int not null check (amount >= 0), -- 0: given by an admin
  status text not null default 'pending' check (status in ('pending', 'paid', 'extra')), -- extra: paid, but the post is gone
  created_at timestamptz not null default now(),
  paid_at timestamptz
);
alter table public.boosts enable row level security;
revoke all on public.boosts from public, anon, authenticated;
grant select on public.boosts to authenticated;
drop policy if exists "Own boosts and admins" on public.boosts;
create policy "Own boosts and admins" on public.boosts for select to authenticated using (user_id = auth.uid() or public.is_admin());

create or replace function public.post_for_boost(p_section text, p_post uuid, out owner_id uuid, out title text, out campus_id text, out status text, out over boolean)
language sql stable security definer set search_path = '' as $$
  select x.* from (
    select seller_id, title, campus_id, status, false from public.marketplace_listings where p_section = 'market' and id = p_post
    union all select owner_id, title, campus_id, status, false from public.listings where p_section = 'housing' and id = p_post
    union all select user_id, 'Roommate post', campus_id, status, false from public.roommate_requests where p_section = 'roommates' and id = p_post
    union all select organizer_id, title, campus_id, status, event_date < now() from public.campus_events where p_section = 'events' and id = p_post
    union all select provider_id, title, campus_id, status, false from public.campus_services where p_section = 'services' and id = p_post
    union all select user_id, name, campus_id, status, false from public.kitchen_chefs where p_section = 'food' and id = p_post) x
$$;

-- Adds the days to what is left and puts the post on top. Null when the post is gone.
create or replace function public.add_boost(p_section text, p_post uuid, p_days int) returns timestamptz language plpgsql security definer set search_path = '' as $$
declare t text := case p_section when 'market' then 'marketplace_listings' when 'housing' then 'listings' when 'roommates' then 'roommate_requests'
    when 'events' then 'campus_events' when 'services' then 'campus_services' when 'food' then 'kitchen_chefs' end; ends timestamptz;
begin
  execute format('update public.%I set featured_until = greatest(coalesce(featured_until, now()), now()) + make_interval(days => $2), bumped_at = now() where id = $1 returning featured_until', t) into ends using p_post, p_days;
  if p_section in ('market', 'housing') and ends is not null then -- the names older apps read
    execute format('update public.%I set is_featured = true, is_boosted = true, boost_expires_at = $2 where id = $1', t) using p_post, ends;
  end if;
  return ends;
end $$;

create or replace function public.start_boost(p_user uuid, p_section text, p_post uuid, p_days int, p_reference text, out amount int, out title text, out campus_id text)
language plpgsql security definer set search_path = '' as $$
declare p record;
begin
  select * into p from public.post_for_boost(p_section, p_post);
  if p.owner_id is distinct from p_user or p_user is null then raise exception 'We can''t find that post.' using errcode = 'P0001'; end if;
  if p.status is distinct from 'active' then raise exception 'Only a post that is live can be boosted.' using errcode = 'P0001'; end if;
  if p.over then raise exception 'This event has already started.' using errcode = 'P0001'; end if;
  if not exists (select 1 from public.sections s where s.campus_id = p.campus_id and s.section = p_section and s.status in ('on', 'testers')) then
    raise exception 'This part of Plaza isn''t open right now, so a boost wouldn''t help.' using errcode = 'P0001';
  end if;
  select (b ->> 'price')::int into amount from public.prices r, jsonb_array_elements(r.boosts) b where r.campus_id = p.campus_id and (b ->> 'days')::int = p_days;
  if amount is null then raise exception 'The boost prices have changed. Close this and try again.' using errcode = 'P0001'; end if;
  title := p.title; campus_id := p.campus_id;
  insert into public.boosts (reference, user_id, section, post_id, days, amount) values (p_reference, p_user, p_section, p_post, p_days, amount);
end $$;

-- Paystack said this reference is paid. Calling it twice changes nothing the second time.
create or replace function public.confirm_boost(p_reference text, p_amount numeric) returns text language plpgsql security definer set search_path = '' as $$
declare b public.boosts; ends timestamptz; name text;
begin
  select * into b from public.boosts where reference = p_reference for update;
  if b.reference is null then return 'unknown'; end if;
  if b.status <> 'pending' then return b.status; end if;
  if p_amount < b.amount then return 'short'; end if;
  ends := public.add_boost(b.section, b.post_id, b.days);
  update public.boosts set status = case when ends is null then 'extra' else 'paid' end, paid_at = now() where reference = b.reference;
  if ends is null then return 'extra'; end if;
  select title into name from public.post_for_boost(b.section, b.post_id);
  perform public.plaza_notify(b.user_id, 'system', 'Your boost is on', format('We got your ₦%s. "%s" is at the top until %s.', to_char(b.amount, 'FM999,999,999'), name, to_char(ends at time zone 'Africa/Lagos', 'FMDD Mon, HH24:MI')),
    jsonb_build_object('section', b.section, 'post_id', b.post_id));
  return 'paid';
end $$;

-- An admin gives a boost, or ends one with 0 days.
create or replace function public.admin_boost(p_section text, p_post uuid, p_days int) returns timestamptz language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); p record; ends timestamptz;
begin
  if p_days is null or p_days not between 0 and 90 then raise exception 'Choose up to 90 days.' using errcode = '22023'; end if;
  select * into p from public.post_for_boost(p_section, p_post);
  if p.title is null then raise exception 'We can''t find that post.' using errcode = '22023'; end if;
  if p_days > 0 then
    ends := public.add_boost(p_section, p_post, p_days);
    insert into public.boosts (reference, user_id, section, post_id, days, amount, status, paid_at) values ('ADMIN_' || gen_random_uuid(), p.owner_id, p_section, p_post, p_days, 0, 'paid', now());
  else
    if p_section in ('market', 'housing') then
      execute format('update public.%I set is_featured = false, is_boosted = false, boost_expires_at = null where id = $1', case p_section when 'market' then 'marketplace_listings' else 'listings' end) using p_post;
    end if;
    execute format('update public.%I set featured_until = null, bumped_at = null where id = $1', case p_section when 'market' then 'marketplace_listings' when 'housing' then 'listings'
      when 'roommates' then 'roommate_requests' when 'events' then 'campus_events' when 'services' then 'campus_services' when 'food' then 'kitchen_chefs' end) using p_post;
  end if;
  insert into public.admin_audit_logs (admin_id, admin_name, action, target, category, campus_id, target_id, details)
    values (auth.uid(), who, case when p_days > 0 then 'Gave a boost' else 'Ended a boost' end, p.title, 'Content', p.campus_id, p_post, case when p_days > 0 then format('%s days', p_days) end);
  return ends;
end $$;

-- ── Ticket money ────────────────────────────────────────
-- One row for each ticket sold. It stays when the ticket or the buyer's account is deleted, because the organizer is still owed.
create table if not exists public.ticket_sales (
  ticket_id uuid primary key,
  event_id uuid not null,
  organizer_id uuid,
  event_title text not null,
  campus_id text,
  gross int not null check (gross > 0),
  percent numeric(4, 1) not null,
  plaza_share int not null,
  organizer_share int not null,
  payout_id uuid,
  created_at timestamptz not null default now(),
  check (plaza_share >= 0 and organizer_share >= 0 and plaza_share + organizer_share = gross)
);
create index if not exists ticket_sales_event on public.ticket_sales (event_id);
create table if not exists public.payout_accounts (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  bank text not null, account_number text not null, account_name text not null,
  updated_at timestamptz not null default now()
);
create table if not exists public.payouts (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null, event_title text not null, organizer_id uuid, campus_id text,
  tickets int not null, amount int not null check (amount > 0),
  bank text not null, account_number text not null, account_name text not null,
  bank_reference text not null, paid_by uuid, paid_by_name text, paid_at timestamptz not null default now()
);
create unique index if not exists payouts_bank_reference on public.payouts (lower(bank_reference)); -- one transfer is recorded once
alter table public.ticket_sales enable row level security;
alter table public.payout_accounts enable row level security;
alter table public.payouts enable row level security;
revoke all on public.ticket_sales, public.payout_accounts, public.payouts from public, anon, authenticated; -- read through the functions below
grant select on public.payout_accounts to authenticated;
drop policy if exists "Own bank details" on public.payout_accounts;
create policy "Own bank details" on public.payout_accounts for select to authenticated using (user_id = auth.uid());

create or replace function public.event_money_rules() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'INSERT' then
    new.ticket_percent := coalesce((select ticket_percent from public.prices where campus_id = coalesce(new.campus_id, 'fulafia')), 5);
    return new;
  end if;
  if not exists (select 1 from public.ticket_sales where event_id = old.id) then
    if tg_op = 'DELETE' then return old; end if;
    if auth.uid() is not null and not public.is_admin() then new.ticket_percent := old.ticket_percent; end if;
    return new;
  end if;
  if tg_op = 'DELETE' then raise exception 'People bought tickets for this event, so it can''t be deleted.' using errcode = 'P0001', hint = 'tickets_sold'; end if;
  new.ticket_percent := old.ticket_percent;
  if auth.uid() is not null and not public.is_admin() and (new.event_date < old.event_date or new.is_free is distinct from old.is_free) then
    raise exception 'People already bought tickets, so the event can''t be moved earlier or made free. Contact support.' using errcode = 'P0001', hint = 'tickets_sold';
  end if;
  return new;
end $$;
drop trigger if exists money_rules on public.campus_events;
create trigger money_rules before insert or update or delete on public.campus_events for each row execute function public.event_money_rules();

create or replace function public.record_ticket_sale() returns trigger language plpgsql security definer set search_path = '' as $$
declare e public.campus_events; cut int;
begin
  if coalesce(new.price_paid, 0) <= 0 or new.payment_reference is null then return new; end if;
  select * into e from public.campus_events where id = new.event_id;
  cut := round(new.price_paid * coalesce(e.ticket_percent, 0) / 100);
  insert into public.ticket_sales (ticket_id, event_id, organizer_id, event_title, campus_id, gross, percent, plaza_share, organizer_share)
    values (new.id, new.event_id, e.organizer_id, coalesce(e.title, new.event_title), e.campus_id, new.price_paid, coalesce(e.ticket_percent, 0), cut, new.price_paid - cut) on conflict do nothing;
  return new;
end $$;
drop trigger if exists record_sale on public.event_tickets;
create trigger record_sale after insert on public.event_tickets for each row execute function public.record_ticket_sale();

-- Paystack said this ticket is paid. The same reference always gives the same ticket, and an error reaches Paystack, which asks again.
create or replace function public.issue_paid_ticket(p_reference text, p_event uuid, p_user uuid, p_name text, p_type text, p_amount numeric, p_channel text)
returns public.event_tickets language plpgsql security definer set search_path = '' as $$
declare e public.campus_events; t public.event_tickets;
begin
  select * into e from public.campus_events where id = p_event for update;
  select * into t from public.event_tickets where payment_reference = p_reference;
  if t.id is not null then return t; end if;
  if e.id is null then raise exception 'The event is gone'; end if;
  insert into public.event_tickets (event_id, event_title, venue, event_date, time_string, banner_url, user_id, user_name, ticket_type, price_paid, ticket_code, payment_reference, is_paid, payment_method, status, purchased_at)
    values (e.id, e.title, e.venue, e.event_date, e.time_string, coalesce(e.banner_url, ''), p_user, coalesce(nullif(left(btrim(p_name), 80), ''), 'Guest'), case when p_type = 'vip' then 'vip' else 'regular' end,
      round(p_amount), 'PLZ-EVT-' || upper(left(replace(gen_random_uuid()::text, '-', ''), 10)), p_reference, true, coalesce(p_channel, 'paystack'), 'valid', now()) returning * into t;
  update public.campus_events set attendees_count = coalesce(attendees_count, 0) + 1 where id = e.id;
  return t;
end $$;

create or replace function public.set_payout_account(p_bank text, p_number text, p_name text) returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); n text := regexp_replace(coalesce(p_number, ''), '\s', '', 'g'); had boolean;
begin
  if me is null or not exists (select 1 from public.profiles where id = me and not coalesce(is_suspended, false)) then raise exception 'Sign in first.' using errcode = '42501'; end if;
  if length(btrim(coalesce(p_bank, ''))) not between 2 and 60 then raise exception 'Choose your bank.' using errcode = 'P0001'; end if;
  if n !~ '^\d{10}$' then raise exception 'An account number has 10 digits.' using errcode = 'P0001'; end if;
  if length(btrim(coalesce(p_name, ''))) not between 3 and 100 then raise exception 'Type the name on the account.' using errcode = 'P0001'; end if;
  had := exists (select 1 from public.payout_accounts where user_id = me);
  insert into public.payout_accounts (user_id, bank, account_number, account_name) values (me, btrim(p_bank), n, btrim(p_name))
    on conflict (user_id) do update set bank = excluded.bank, account_number = excluded.account_number, account_name = excluded.account_name, updated_at = now()
    where (public.payout_accounts.bank, public.payout_accounts.account_number, public.payout_accounts.account_name) is distinct from (excluded.bank, excluded.account_number, excluded.account_name);
  if had and found then
    perform public.plaza_notify(me, 'system', 'Your bank details changed', format('Ticket money now goes to %s, account ending %s. If this wasn''t you, contact support right away.', btrim(p_bank), right(n, 4)), '{}'::jsonb);
  end if;
end $$;

-- What each event sold, who gets what, and whether it can be paid. Only the functions below call it.
create or replace function public.event_money(p_event uuid default null)
returns table (event_id uuid, organizer_id uuid, title text, campus_id text, event_date timestamptz, tickets int, cancelled int, gross int, percent numeric, plaza_share int, organizer_share int, paid_out int, owed int, owed_tickets int, state text)
language sql stable security definer set search_path = '' as $$
  select m.event_id, m.organizer_id, coalesce(e.title, m.title), m.campus_id, e.event_date, m.tickets, m.cancelled, m.gross, m.percent, m.plaza_share, m.organizer_share, m.paid_out, m.owed, m.owed_tickets,
    case when m.owed = 0 then case when m.paid_out > 0 then 'paid' else 'nothing' end
      when e.status is distinct from 'active' then 'check' -- closed or taken down: buyers may need their money back
      when e.event_date + interval '24 hours' > now() then 'waiting'
      when a.user_id is null then 'no_bank' else 'ready' end
  from (
    select s.event_id, max(s.organizer_id::text)::uuid organizer_id, max(s.event_title) title, max(s.campus_id) campus_id, max(s.percent) percent,
      count(*) filter (where s.live)::int tickets, count(*) filter (where not s.live)::int cancelled,
      coalesce(sum(s.gross) filter (where s.live), 0)::int gross, coalesce(sum(s.plaza_share) filter (where s.live), 0)::int plaza_share, coalesce(sum(s.organizer_share) filter (where s.live), 0)::int organizer_share,
      coalesce(sum(s.organizer_share) filter (where s.payout_id is not null), 0)::int paid_out,
      coalesce(sum(s.organizer_share) filter (where s.live and s.payout_id is null), 0)::int owed, (count(*) filter (where s.live and s.payout_id is null))::int owed_tickets
    from (select x.*, x.payout_id is not null or t.status is distinct from 'cancelled' as live from public.ticket_sales x left join public.event_tickets t on t.id = x.ticket_id
      where p_event is null or x.event_id = p_event) s group by s.event_id) m
  left join public.campus_events e on e.id = m.event_id left join public.payout_accounts a on a.user_id = m.organizer_id
$$;

-- For the organizer
create or replace function public.my_event_money(p_event uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare e public.campus_events; m record;
begin
  select * into e from public.campus_events where id = p_event;
  if auth.uid() is null or e.organizer_id is distinct from auth.uid() then raise exception 'Only the organizer sees this.' using errcode = '42501'; end if;
  select * into m from public.event_money(p_event);
  return jsonb_build_object('tickets', coalesce(m.tickets, 0), 'gross', coalesce(m.gross, 0), 'percent', coalesce(m.percent, e.ticket_percent, 0), 'plaza_share', coalesce(m.plaza_share, 0), 'your_share', coalesce(m.organizer_share, 0),
    'paid_out', coalesce(m.paid_out, 0), 'owed', coalesce(m.owed, 0), 'state', coalesce(m.state, 'nothing'), 'pay_after', e.event_date + interval '24 hours');
end $$;

create or replace function public.admin_payouts(p_campus text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.need_admin();
  return jsonb_build_object(
    'events', (select coalesce(jsonb_agg(to_jsonb(m) || jsonb_build_object('organizer', coalesce(p.full_name, 'Deleted account'), 'verified', coalesce(p.is_verified, false), 'phone', p.phone_number, 'suspended', coalesce(p.is_suspended, false),
        'bank', a.bank, 'account_number', a.account_number, 'account_name', a.account_name, 'bank_changed', a.updated_at)
        order by array_position(array['ready', 'check', 'no_bank', 'waiting', 'paid', 'nothing'], m.state), m.event_date), '[]')
      from public.event_money() m left join public.profiles p on p.id = m.organizer_id left join public.payout_accounts a on a.user_id = m.organizer_id
      where (p_campus is null or m.campus_id = p_campus) and (m.owed > 0 or m.cancelled > 0)),
    'done', (select coalesce(jsonb_agg(to_jsonb(d) order by d.paid_at desc), '[]') from (select o.id, o.event_title, o.amount, o.tickets, o.bank, right(o.account_number, 4) as ending, o.account_name, o.bank_reference, o.paid_by_name, o.paid_at
      from public.payouts o where p_campus is null or o.campus_id = p_campus order by o.paid_at desc limit 50) d));
end $$;

-- After the admin sent the money. p_amount and p_number are what they saw, so a late change can't slip by.
create or replace function public.mark_paid_out(p_event uuid, p_amount int, p_number text, p_bank_reference text) returns uuid language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); m record; a public.payout_accounts; made uuid;
begin
  if length(btrim(coalesce(p_bank_reference, ''))) not between 4 and 100 then raise exception 'Type the reference of the bank transfer.' using errcode = 'P0001'; end if;
  perform 1 from public.campus_events where id = p_event for update; -- no ticket and no second payout at the same time
  perform 1 from public.ticket_sales where event_id = p_event for update;
  select * into m from public.event_money(p_event);
  if m.state is null or m.owed = 0 then raise exception 'Nothing is left to pay for this event.' using errcode = 'P0001'; end if;
  if m.state = 'waiting' or m.event_date + interval '24 hours' > now() then raise exception 'Wait until a day after the event.' using errcode = 'P0001'; end if;
  if m.state = 'no_bank' then raise exception 'The organizer hasn''t added bank details yet.' using errcode = 'P0001'; end if;
  select * into a from public.payout_accounts where user_id = m.organizer_id for update;
  if a.user_id is null then raise exception 'The organizer hasn''t added bank details yet.' using errcode = 'P0001'; end if;
  if m.owed is distinct from p_amount then raise exception 'The amount is now ₦%. Reload the page and check again.', m.owed using errcode = 'P0001'; end if;
  if a.account_number is distinct from p_number then raise exception 'The bank details changed. Reload the page and check again.' using errcode = 'P0001'; end if;
  begin
    insert into public.payouts (event_id, event_title, organizer_id, campus_id, tickets, amount, bank, account_number, account_name, bank_reference, paid_by, paid_by_name)
      values (p_event, m.title, m.organizer_id, m.campus_id, m.owed_tickets, m.owed, a.bank, a.account_number, a.account_name, btrim(p_bank_reference), auth.uid(), who) returning id into made;
  exception when unique_violation then raise exception 'That transfer reference is already recorded.' using errcode = 'P0001'; end;
  update public.ticket_sales s set payout_id = made where s.event_id = p_event and s.payout_id is null
    and not exists (select 1 from public.event_tickets t where t.id = s.ticket_id and t.status = 'cancelled');
  insert into public.admin_audit_logs (admin_id, admin_name, action, target, category, campus_id, target_user_id, target_id, details)
    values (auth.uid(), who, 'Paid an organizer', m.title, 'Content', m.campus_id, m.organizer_id, p_event, format('₦%s for %s tickets, transfer %s', m.owed, m.owed_tickets, btrim(p_bank_reference)));
  perform public.plaza_notify(m.organizer_id, 'system', 'Your ticket money is on its way', format('We sent ₦%s for "%s" to your %s account ending %s.', to_char(m.owed, 'FM999,999,999'), m.title, a.bank, right(a.account_number, 4)),
    jsonb_build_object('section', 'events', 'post_id', p_event));
  return made;
end $$;

-- ── Who may call what ───────────────────────────────────
revoke execute on function public.start_boost(uuid, text, uuid, int, text), public.confirm_boost(text, numeric), public.add_boost(text, uuid, int), public.post_for_boost(text, uuid),
  public.issue_paid_ticket(text, uuid, uuid, text, text, numeric, text), public.event_money(uuid), public.record_ticket_sale(), public.event_money_rules(), public.end_old_boosts(), public.add_campus_prices() from public, anon, authenticated;
grant execute on function public.start_boost(uuid, text, uuid, int, text), public.confirm_boost(text, numeric), public.issue_paid_ticket(text, uuid, uuid, text, text, numeric, text) to service_role;
revoke execute on function public.set_prices(text, jsonb, numeric), public.admin_boost(text, uuid, int), public.set_payout_account(text, text, text), public.my_event_money(uuid),
  public.admin_payouts(text), public.mark_paid_out(uuid, int, text, text) from public, anon;
grant execute on function public.set_prices(text, jsonb, numeric), public.admin_boost(text, uuid, int), public.set_payout_account(text, text, text), public.my_event_money(uuid),
  public.admin_payouts(text), public.mark_paid_out(uuid, int, text, text) to authenticated;

-- People could write their own payment records and mark them paid. Only the payment function writes them.
drop policy if exists "Authenticated users can create payments" on public.payments;
drop policy if exists "Users can insert own pending payments." on public.payments;
drop policy if exists "Users and Admins can update payments" on public.payments;
revoke insert, update, delete, truncate on public.payments, public.transactions from anon, authenticated;
revoke truncate on public.event_tickets from anon, authenticated;

-- Tickets already sold (none on the live server when this was written) and boosts that ended long ago
insert into public.ticket_sales (ticket_id, event_id, organizer_id, event_title, campus_id, gross, percent, plaza_share, organizer_share)
  select t.id, t.event_id, e.organizer_id, coalesce(e.title, t.event_title), e.campus_id, t.price_paid, 0, 0, t.price_paid from public.event_tickets t left join public.campus_events e on e.id = t.event_id
  where t.price_paid > 0 and t.payment_reference is not null on conflict do nothing;
update public.listings set is_featured = false, is_boosted = false where (is_featured or is_boosted) and coalesce(featured_until, boost_expires_at, '-infinity') < now();
update public.marketplace_listings set is_featured = false, is_boosted = false where (is_featured or is_boosted) and coalesce(featured_until, boost_expires_at, '-infinity') < now();
notify pgrst, 'reload schema';
