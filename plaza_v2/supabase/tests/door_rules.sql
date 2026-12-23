-- As on the live server
alter table event_tickets add column if not exists check_in_at timestamptz, add column if not exists check_in_by uuid, add column if not exists check_in_gate text, add column if not exists claim_token text, add column if not exists claimed_by_user_id uuid, add column if not exists claimed_at timestamptz, add column if not exists transferred_from_user_id uuid;
create table if not exists event_gatekeeper_pins (id uuid primary key default gen_random_uuid(), event_id uuid not null, pin_code text not null, gate_label text, created_by uuid, is_active boolean default true, created_at timestamptz default now(), expires_at timestamptz);
alter table event_gatekeeper_pins enable row level security; grant all on event_gatekeeper_pins to anon, authenticated;
create policy "Organizers manage gatekeeper pins" on event_gatekeeper_pins for all using (exists (select 1 from campus_events e where e.id = event_id and (e.organizer_id = auth.uid() or is_admin())));
create policy "Volunteers verify active pins" on event_gatekeeper_pins for select using (is_active = true);
create policy "Event organizers can update ticket status." on event_tickets for update using (exists (select 1 from campus_events e where e.id = event_id and e.organizer_id = auth.uid()));
create policy "Event organizers can view attendees." on event_tickets for select using (exists (select 1 from campus_events e where e.id = event_id and e.organizer_id = auth.uid()));
grant select, update on event_tickets to authenticated;

-- O organizer, H helper, X stranger, G guest
create or replace function pg_temp.id(p text) returns uuid language sql as $$ select ('d0000000-0000-0000-0000-00000000000' || case p when 'O' then 'a' when 'H' then 'b' when 'X' then 'c' when 'G' then 'd' else 'e' end)::uuid $$;
insert into auth.users (id, email) select pg_temp.id(p), 'door' || p || '@x.co' from unnest(array['O','H','X','G']) p;
update profiles set full_name = 'Door ' || right(id::text, 1), campus_id = 'fulafia', is_admin = false where id::text like 'd0000000-%';
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got = want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
create or replace function pg_temp.try(p text, q text) returns text language plpgsql as $$ declare n int; r text; begin
  perform set_config('request.jwt.claim.sub', case when p = '' then '' else pg_temp.id(p)::text end, false); if p = '' then set local role anon; else set local role authenticated; end if;
  if q ~* '^select' then execute q into r; else execute q; get diagnostics n = row_count; r := n; end if; reset role; perform set_config('request.jwt.claim.sub', '', false); return r;
  exception when others then reset role; perform set_config('request.jwt.claim.sub', '', false); return case when sqlstate = '42501' then 'refused' else 'no: ' || sqlerrm end; end $$;
create or replace function pg_temp.ev(n int) returns uuid language sql as $$ select ('d0000000-0000-0000-0000-0000000000f' || n)::uuid $$;
alter table campus_events disable trigger user;
insert into campus_events (id, organizer_id, title, venue, event_date, is_free, status, campus_id, attendees_count, banner_url) select pg_temp.ev(n), pg_temp.id('O'), 'Door ' || n, 'Hall', now() + interval '1 day', true, 'active', 'fulafia', 4, '' from generate_series(1, 2) n;
alter table campus_events enable trigger user;
alter table event_tickets disable trigger user;
insert into event_tickets (event_id, event_title, venue, event_date, user_id, user_name, ticket_type, price_paid, ticket_code, status, claim_token)
  select pg_temp.ev(e), 'Door', 'Hall', now(), pg_temp.id('G'), 'Guest', 'regular', 0, c, s, 'claim-' || c from (values (1, 'DOOR-A', 'valid'), (1, 'DOOR-B', 'valid'), (1, 'DOOR-C', 'cancelled'), (2, 'DOOR-D', 'valid'), (1, 'DOOR-E', 'valid')) v(e, c, s);
alter table event_tickets enable trigger user;
insert into event_gatekeeper_pins (event_id, pin_code, gate_label) values (pg_temp.ev(1), '123456', 'North gate'); insert into event_gatekeeper_pins (event_id, pin_code, expires_at) values (pg_temp.ev(1), '999999', now() - interval '1 minute');
create or replace function pg_temp.scan(p text, code text, e int default 1) returns text language sql volatile as $$ select pg_temp.try(p, format('select check_in_event_ticket(%L, %L)->>''status''', code, pg_temp.ev(e))) $$;
create or replace function pg_temp.pin(p text, code text) returns text language sql volatile as $$ select pg_temp.try(p, format('select verify_gatekeeper_pin(%L, %L)->>''valid''', pg_temp.ev(1), code)) $$;
select pg_temp.ok('before: a stranger can read door PINs', pg_temp.try('X', 'select count(*) from event_gatekeeper_pins'), '2');

\i door_rules.sql
\i door_rules.sql

select pg_temp.ok('a stranger can''t read door PINs', pg_temp.try('X', 'select count(*) from event_gatekeeper_pins'), '0');
select pg_temp.ok('the organizer can', pg_temp.try('O', 'select count(*) from event_gatekeeper_pins'), '2');
select pg_temp.ok('the organizer can add one', pg_temp.try('O', format('insert into event_gatekeeper_pins (event_id, pin_code, gate_label) values (%L, ''555555'', ''Side'')', pg_temp.ev(1))), '1');
select pg_temp.ok('a stranger can''t add one', pg_temp.try('X', format('insert into event_gatekeeper_pins (event_id, pin_code) values (%L, ''1'')', pg_temp.ev(1))), 'refused');
select pg_temp.ok('signed out: can''t check in', pg_temp.scan('', 'DOOR-A'), 'refused');
select pg_temp.ok('a stranger can''t check in', pg_temp.scan('X', 'DOOR-A'), 'not_allowed');
select pg_temp.ok('the guest can''t check themself in', pg_temp.scan('G', 'DOOR-A'), 'not_allowed');
select pg_temp.ok('a helper needs the PIN', pg_temp.scan('H', 'DOOR-A'), 'not_allowed');
select pg_temp.ok('a stranger sees no numbers', pg_temp.try('X', format('select door_status(%L) ? ''inside''', pg_temp.ev(1))), 'false');
select pg_temp.ok('an expired PIN is refused', pg_temp.pin('H', '999999'), 'false');
select pg_temp.ok('the right PIN works', pg_temp.pin('H', ' 123456 '), 'true');
select pg_temp.ok('the helper lets a guest in', pg_temp.scan('H', ' door-a '), 'admitted');
select pg_temp.ok('the gate comes from the PIN', (select check_in_gate || '/' || (check_in_by = pg_temp.id('H')) from event_tickets where ticket_code = 'DOOR-A'), 'North gate/true');
select pg_temp.ok('not twice', pg_temp.scan('H', 'DOOR-A'), 'already_used');
select pg_temp.ok('a cancelled ticket is refused', pg_temp.scan('H', 'DOOR-C'), 'invalid');
select pg_temp.ok('another event''s ticket is refused', pg_temp.scan('H', 'DOOR-D'), 'wrong_event');
select pg_temp.ok('the PIN is for one event only', pg_temp.scan('H', 'DOOR-D', 2), 'not_allowed');
select pg_temp.ok('a made-up code is refused', pg_temp.scan('H', 'NOPE'), 'invalid');
select pg_temp.ok('the count is right', pg_temp.try('H', format('select (door_status(%L)->>''inside'') || ''/'' || (door_status(%L)->>''tickets'')', pg_temp.ev(1), pg_temp.ev(1))), '1/3');
select pg_temp.ok('people going isn''t counted twice', (select attendees_count::text from campus_events where id = pg_temp.ev(1)), '4');
select pg_temp.ok('the organizer scans without a PIN', pg_temp.scan('O', 'DOOR-B'), 'admitted');
select pg_temp.ok('the organizer can''t rewrite a ticket', pg_temp.try('O', format('update event_tickets set user_id = %L where ticket_code = ''DOOR-E''', pg_temp.id('O'))), '0');
select pg_temp.ok('the organizer switches the PIN off', pg_temp.try('O', 'update event_gatekeeper_pins set is_active = false where pin_code = ''123456'''), '1');
select pg_temp.ok('then the helper is out', pg_temp.scan('H', 'DOOR-E'), 'not_allowed');
select pg_temp.ok('guess ' || n, pg_temp.pin('X', '00000' || n), 'false') from generate_series(1, 8) n;
select pg_temp.ok('after 8 wrong guesses the right one is refused too', pg_temp.pin('X', '555555'), 'false');
select pg_temp.ok('someone else can still use it', pg_temp.pin('H', '555555'), 'true');
create or replace function pg_temp.claim(p text, who text, code text) returns text language sql volatile as $$ select pg_temp.try(p, format('select claim_event_ticket(%L, %L, ''Fake name'')->>''success''', 'claim-' || code, pg_temp.id(who))) $$;
select pg_temp.ok('signed out: can''t claim', pg_temp.claim('', 'X', 'DOOR-E'), 'refused');
select pg_temp.ok('can''t claim for someone else', pg_temp.claim('X', 'H', 'DOOR-E'), 'false');
select pg_temp.ok('can''t claim a used ticket', pg_temp.claim('X', 'X', 'DOOR-A'), 'false');
select pg_temp.ok('can claim your own link', pg_temp.claim('X', 'X', 'DOOR-E'), 'true');
select pg_temp.ok('with your real name', (select user_name from event_tickets where ticket_code = 'DOOR-E'), 'Door c');
select pg_temp.ok('only once', pg_temp.claim('H', 'H', 'DOOR-E'), 'false');
