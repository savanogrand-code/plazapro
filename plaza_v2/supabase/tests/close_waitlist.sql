-- Runs after come_back.sql. Sets the waitlist up as it is on the server first.
\set ON_ERROR_STOP 1
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got is not distinct from want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
create or replace function pg_temp.try(who name, q text) returns text language plpgsql as $$ begin
  execute format('set local role %I', who); execute q; reset role; return 'worked';
  exception when others then reset role; return case when sqlstate = '42501' then 'refused' else sqlerrm end; end $$;
alter trigger trg_waitlist on public.campus_waitlist rename to trg_waitlist_pioneer_email; -- its name on the server
create table if not exists public.waitlist_entries (id uuid primary key default gen_random_uuid(), full_name text, phone_number text, ticket_id text);
alter table public.waitlist_entries enable row level security;
drop policy if exists "Allow public anonymous waitlist submissions" on public.waitlist_entries;
create policy "Allow public anonymous waitlist submissions" on public.waitlist_entries for insert to anon, authenticated with check (true);
drop policy if exists "Allow public insert into campus_waitlist" on public.campus_waitlist;
create policy "Allow public insert into campus_waitlist" on public.campus_waitlist for insert to anon, authenticated with check (true);
grant all on public.campus_waitlist, public.waitlist_entries to anon, authenticated;
create or replace function public.get_waitlist_metrics() returns jsonb language sql security definer as $$ select '{}'::jsonb $$;
create temp table was as select (select count(*) from public.campus_waitlist) n;
select pg_temp.ok('before: the lists are open', pg_temp.try('anon', $$insert into public.campus_waitlist (full_name) values ('Before')$$) || ' ' || pg_temp.try('authenticated', $$insert into public.waitlist_entries (full_name) values ('Before')$$), 'worked worked');

begin;
\i close_waitlist.sql
commit;
begin;
\i close_waitlist.sql
commit;

select pg_temp.ok(who || ' can’t ' || what || ' ' || t, pg_temp.try(who, replace(q, 'T', 'public.' || t)), 'refused')
  from unnest(array['anon', 'authenticated']) who, unnest(array['campus_waitlist', 'waitlist_entries']) t,
  (values ('join', $$insert into T (full_name) values ('Late')$$), ('change', $$update T set full_name = 'x'$$), ('empty', $$delete from T$$)) x(what, q);
select pg_temp.ok('nobody was lost', (select count(*)::text from public.campus_waitlist), (select (n + 1)::text from was));
create temp table asked as select count(*) n from net.calls;
insert into public.campus_waitlist (full_name, email) values ('By staff', 'staff@x.co');
select pg_temp.ok('a new row sends no email', (select count(*)::text from net.calls), (select n::text from asked));
select pg_temp.ok('no trigger, sender or counter is left', (select count(*)::text from pg_trigger where tgname = 'trg_waitlist_pioneer_email') || coalesce(to_regprocedure('public.notify_waitlist_pioneer_email()')::text, '-') || coalesce(to_regprocedure('public.get_waitlist_metrics()')::text, '-'), '0--');
select pg_temp.ok('admins can still read it', (select count(*)::text from pg_policies where tablename = 'campus_waitlist' and cmd = 'SELECT') || has_table_privilege('authenticated', 'public.campus_waitlist', 'select'), '1true');
