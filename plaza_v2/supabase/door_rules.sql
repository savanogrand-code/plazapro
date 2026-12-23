-- The door: who may check tickets, and how a ticket changes hands.
-- Run once as supabase_admin, after a fresh backup (safe to run more than once).
--   1. Anyone, signed in or not, could mark any ticket as used. Now only the organizer, an admin, or a helper with a working door PIN.
--   2. Anyone could read every door PIN. Now only the organizer and admins can, and wrong guesses are limited.
--   3. A cancelled ticket was let in. An organizer could rewrite a ticket, also its owner. Both closed.
--   4. Checking someone in counted them a second time as "going". No longer.
--   5. A ticket could be claimed for another person, or without signing in. Now only for yourself, and only while it's unused.

create table if not exists public.door_helpers (
  event_id uuid not null references public.campus_events(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  pin_id uuid not null references public.event_gatekeeper_pins(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (event_id, user_id)
);
create table if not exists public.door_pin_tries (user_id uuid not null, at timestamptz not null default now());
create index if not exists door_pin_tries_user on public.door_pin_tries (user_id, at);
alter table public.door_helpers enable row level security;
alter table public.door_pin_tries enable row level security;
revoke all on public.door_helpers, public.door_pin_tries from anon, authenticated;

drop policy if exists "Volunteers verify active pins" on public.event_gatekeeper_pins;
revoke all on public.event_gatekeeper_pins from anon;
drop policy if exists "Event organizers can update ticket status." on public.event_tickets;

-- Which door this person works at, or null when they may not check tickets
create or replace function public.my_door(p_event uuid) returns text
language sql stable security definer set search_path = '' as $$
  select coalesce(
    (select 'Organizer' from public.campus_events where id = p_event and auth.uid() is not null and (organizer_id = auth.uid() or public.is_admin())),
    (select coalesce(p.gate_label, 'Main Gate') from public.door_helpers h join public.event_gatekeeper_pins p on p.id = h.pin_id
      where h.event_id = p_event and h.user_id = auth.uid() and p.event_id = p_event and p.is_active and (p.expires_at is null or p.expires_at > now())));
$$;

-- For the scanner: whether this person may scan, and how many are in
create or replace function public.door_status(p_event uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('gate', d.gate, 'title', e.title) || case when d.gate is null then '{}'::jsonb else
    (select jsonb_build_object('inside', count(*) filter (where status = 'used'), 'tickets', count(*)) from public.event_tickets where event_id = p_event and status in ('valid', 'used')) end
  from public.campus_events e cross join lateral (select public.my_door(p_event) as gate) d where e.id = p_event;
$$;

create or replace function public.verify_gatekeeper_pin(p_event_id uuid, p_pin text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); pin record;
begin
  if me is null then return jsonb_build_object('valid', false, 'message', 'Sign in first.'); end if;
  perform pg_advisory_xact_lock(hashtextextended('door' || me::text, 0)); -- one guess at a time
  if (select count(*) from public.door_pin_tries where user_id = me and at > now() - interval '1 hour') >= 8 then
    return jsonb_build_object('valid', false, 'message', 'Too many wrong PINs. Try again in an hour, or ask the organizer to scan.');
  end if;
  select * into pin from public.event_gatekeeper_pins
    where event_id = p_event_id and pin_code = btrim(p_pin) and is_active and (expires_at is null or expires_at > now()) limit 1;
  if not found then
    delete from public.door_pin_tries where at < now() - interval '1 day';
    insert into public.door_pin_tries (user_id) values (me);
    return jsonb_build_object('valid', false, 'message', 'That PIN is wrong or has expired. Ask the organizer for a new one.');
  end if;
  insert into public.door_helpers (event_id, user_id, pin_id) values (p_event_id, me, pin.id)
    on conflict (event_id, user_id) do update set pin_id = excluded.pin_id, created_at = now();
  return jsonb_build_object('valid', true, 'gate_label', pin.gate_label, 'event_id', p_event_id);
end $$;

-- p_gate_label and p_scanner_id are ignored: the server knows both. They stay so older apps don't break.
create or replace function public.check_in_event_ticket(p_ticket_code text, p_event_id uuid, p_gate_label text default 'Main Gate', p_scanner_id uuid default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare gate text := public.my_door(p_event_id); t record;
begin
  if gate is null then
    return jsonb_build_object('success', false, 'status', 'not_allowed', 'message', 'You can''t check tickets for this event. Enter the door PIN again.');
  end if;
  select * into t from public.event_tickets where upper(ticket_code) = upper(btrim(p_ticket_code)) for update;
  if not found then return jsonb_build_object('success', false, 'status', 'invalid', 'message', 'This isn''t a Plaza ticket.'); end if;
  if t.event_id <> p_event_id then return jsonb_build_object('success', false, 'status', 'wrong_event', 'message', 'This ticket is for another event.'); end if;
  if t.status = 'used' then
    return jsonb_build_object('success', false, 'status', 'already_used', 'attendee_name', t.user_name, 'ticket_type', t.ticket_type, 'check_in_at', t.check_in_at,
      'message', 'Already let in' || coalesce(' at ' || to_char(t.check_in_at at time zone 'Africa/Lagos', 'FMHH12:MI AM'), '') || coalesce(' (' || t.check_in_gate || ')', '') || '.');
  end if;
  if t.status is distinct from 'valid' then return jsonb_build_object('success', false, 'status', 'invalid', 'attendee_name', t.user_name, 'message', 'This ticket was cancelled.'); end if;
  update public.event_tickets set status = 'used', check_in_at = now(), check_in_by = auth.uid(), check_in_gate = gate where id = t.id;
  return jsonb_build_object('success', true, 'status', 'admitted', 'message', 'Let them in', 'attendee_name', t.user_name, 'ticket_type', t.ticket_type, 'ticket_code', t.ticket_code, 'check_in_at', now());
end $$;

create or replace function public.claim_event_ticket(p_claim_token text, p_recipient_user_id uuid, p_recipient_user_name text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); t record;
begin
  if me is null or p_recipient_user_id is distinct from me then return jsonb_build_object('success', false, 'message', 'Sign in to claim this ticket.'); end if;
  select * into t from public.event_tickets where claim_token = btrim(p_claim_token) and btrim(p_claim_token) <> '' for update;
  if not found then return jsonb_build_object('success', false, 'message', 'This ticket link is wrong or has expired.'); end if;
  if t.claimed_by_user_id is not null then return jsonb_build_object('success', false, 'message', 'Someone already claimed this ticket.'); end if;
  if t.status is distinct from 'valid' then return jsonb_build_object('success', false, 'message', 'This ticket was already used or cancelled.'); end if;
  update public.event_tickets set transferred_from_user_id = user_id, claimed_by_user_id = me, user_id = me, claimed_at = now(),
    user_name = coalesce((select nullif(btrim(full_name), '') from public.profiles where id = me), 'Guest') where id = t.id;
  return jsonb_build_object('success', true, 'message', 'The ticket is yours now.', 'ticket_code', t.ticket_code, 'event_title', t.event_title);
end $$;

revoke all on function public.my_door(uuid), public.door_status(uuid), public.verify_gatekeeper_pin(uuid, text),
  public.check_in_event_ticket(text, uuid, text, uuid), public.claim_event_ticket(text, uuid, text) from public, anon;
grant execute on function public.my_door(uuid), public.door_status(uuid), public.verify_gatekeeper_pin(uuid, text),
  public.check_in_event_ticket(text, uuid, text, uuid), public.claim_event_ticket(text, uuid, text) to authenticated;

do $$ begin
  if has_function_privilege('anon', 'public.check_in_event_ticket(text,uuid,text,uuid)', 'execute') then raise exception 'Signed-out visitors can still check tickets in. Nothing was changed.'; end if;
end $$;
