-- Runs after moving_out.sql, with its people: 1 a student, 9 an admin
\set ON_ERROR_STOP 1
begin;
\i leaving_season.sql
commit;
begin;
\i leaving_season.sql
commit;
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got is not distinct from want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
create or replace function pg_temp.at(n int, t text) returns text language plpgsql as $$ declare r text; begin
  perform set_config('request.jwt.claims', '{"aal":"aal2","role":"authenticated"}', false);
  perform set_config('request.jwt.claim.sub', case when n = 0 then '' else '66000000-0000-0000-0000-' || lpad(n::text, 12, '0') end, false);
  if n = 0 then set local role anon; else set local role authenticated; end if;
  execute t into r; reset role; perform set_config('request.jwt.claim.sub', '', false); return r;
  exception when others then reset role; perform set_config('request.jwt.claim.sub', '', false); return case when sqlstate = '42501' then 'refused' else 'no: ' || sqlerrm end; end $$;
select pg_temp.ok('off everywhere at first', (select count(*)::text from campuses where leaving_season), '0');
select pg_temp.ok('visitors can''t turn it on', pg_temp.at(0, 'select set_leaving(true)'), 'refused');
select pg_temp.ok('nor can a student', pg_temp.at(1, 'select set_leaving(true)'), 'refused');
select pg_temp.ok('still off', (select count(*)::text from campuses where leaving_season), '0');
select pg_temp.at(9, 'select set_leaving(true, ''fulafia'')');
select pg_temp.ok('an admin turns on one campus', (select string_agg(id, ',') from campuses where leaving_season), 'fulafia');
select pg_temp.ok('everyone can read it', pg_temp.at(0, 'select leaving_season from campuses where id = ''fulafia'''), 'true');
select pg_temp.at(9, 'select set_leaving(true, ''fulafia'')');
select pg_temp.ok('logged once', (select count(*)::text from admin_audit_logs where target = 'Leaving campus card'), '1');
select pg_temp.at(9, 'select set_leaving(true)');
select pg_temp.ok('or every open campus', (select count(*)::text from campuses where is_active and not leaving_season), '0');
select pg_temp.at(9, 'select set_leaving(false)');
select pg_temp.ok('and off again', (select count(*)::text from campuses where leaving_season), '0');
select pg_temp.ok('on or off, nothing else', pg_temp.at(9, 'select set_leaving(null)'), 'no: Choose on or off.');
