-- Runs last. N is a normal person, M the admin of section_rules.sql
\set ON_ERROR_STOP 1
create or replace function pg_temp.id(p text) returns uuid language sql as $$ select ('1a000000-0000-0000-0000-00000000000' || case p when 'N' then '1' when 'U' then '2' else '3' end)::uuid $$;
insert into auth.users (id, email) select pg_temp.id(p), 'launch' || p || '@x.co' from unnest(array['N', 'U', 'M']) p;
update profiles set full_name = 'Launch', role = case when id = pg_temp.id('M') then 'super_admin' else 'student' end, is_admin = id = pg_temp.id('M'), campus_id = 'fulafia', is_suspended = false where id in (pg_temp.id('N'), pg_temp.id('U'), pg_temp.id('M'));
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got = want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
create or replace function pg_temp.try(p text, q text) returns text language plpgsql as $$ declare h text; r text; n int; begin
  perform set_config('request.jwt.claim.sub', case when p = '' then '' else pg_temp.id(p)::text end, false); perform set_config('role', case when p = '' then 'anon' else 'authenticated' end, true);
  if q ~* '^select' then execute q into r; else execute q; get diagnostics n = row_count; r := n; end if; reset role; perform set_config('request.jwt.claim.sub', '', false); return r;
  exception when others then get stacked diagnostics h = pg_exception_hint; reset role; perform set_config('request.jwt.claim.sub', '', false); return coalesce(nullif(h, ''), case when sqlstate = '42501' then 'refused' else sqlerrm end); end $$;
create function pg_temp.states() returns text language sql as $$ select string_agg(section || ' ' || status, ', ' order by section) from sections where campus_id = 'fulafia' $$;
create function pg_temp.paper(p text) returns text language sql volatile as $$ select pg_temp.try(p, format('insert into academic_materials (course_code, course_title, uploader_id, campus_id) values (''LAU 1'', ''Launch'', %L, ''fulafia'')', pg_temp.id(p))) $$;
create function pg_temp.seen(p text) returns text language sql volatile as $$ select pg_temp.try(p, 'select count(*) from academic_materials where course_code = ''LAU 9''') $$;

insert into academic_materials (course_code, course_title, uploader_id, is_verified, campus_id) values ('LAU 9', 'Approved', pg_temp.id('U'), true, 'fulafia');
update sections set status = 'on', who_post = 'everyone', daily_limit = null where section <> 'food'; update sections set fee = 1000 where section = 'events';
create temp table kept as select campus_id, section, who_see, who_post, approval, daily_limit, fee from sections;
select pg_temp.ok('before: visitors see papers', pg_temp.seen(''), '1');

begin;
\i launch_sections.sql
commit;

select pg_temp.ok('three are open, four come later', pg_temp.states(), 'events soon, food soon, housing on, market on, roommates on, services soon, study soon');
select pg_temp.ok('on every campus', (select count(*)::text from campuses c where not exists (select 1 from sections s where s.campus_id = c.id and s.section = 'study' and s.status = 'soon')), '0');
select pg_temp.ok('prices and rules stayed', (select count(*)::text from (select * from kept except select campus_id, section, who_see, who_post, approval, daily_limit, fee from sections) x), '0');
select pg_temp.ok('the app is told', pg_temp.try('N', 'select string_agg(section || can_see || can_post || coalesce(hint, ''''), '','' order by section) from my_sections(''fulafia'') where section in (''events'', ''services'', ''study'')'), 'eventsfalsefalsesection_soon,servicesfalsefalsesection_soon,studyfalsefalsesection_soon');
select pg_temp.ok('a visitor is told too', pg_temp.try('', 'select status || can_see from my_sections(''fulafia'') where section = ''study'''), 'soonfalse');
select pg_temp.ok('papers are away for visitors and others, not for their owner or an admin', pg_temp.seen('') || pg_temp.seen('N') || pg_temp.seen('U') || pg_temp.seen('M'), '0011');
select pg_temp.ok('nobody sends a paper yet, an admin can', pg_temp.paper('N') || ' ' || pg_temp.paper('M'), 'section_soon 1');

select pg_temp.ok('only an admin has the switch', pg_temp.try('N', 'select switch_section(''study'', true)') || ' ' || pg_temp.try('', 'select switch_section(''study'', true)'), 'refused refused');
select pg_temp.ok('a made-up part is refused', pg_temp.try('M', 'select switch_section(''casino'', true)'), 'We can''t find that part of Plaza.');
select pg_temp.ok('one campus opens', pg_temp.try('M', 'select switch_section(''study'', true, ''fulafia'')'), '1');
select pg_temp.ok('and only that one', (select count(*)::text from sections where section = 'study' and status = 'on'), '1');
select pg_temp.ok('papers are back, and people can send them', pg_temp.seen('') || pg_temp.seen('N') || pg_temp.paper('N'), '111');
select pg_temp.ok('a new paper still waits for an admin', (select is_verified::text from academic_materials where uploader_id = pg_temp.id('N')), 'false');
update sections set daily_limit = 1 where section = 'study';
select pg_temp.ok('the daily limit counts papers', pg_temp.paper('N'), 'post_limit');
select pg_temp.ok('every campus opens', pg_temp.try('M', 'select switch_section(''events'', true)'), (select count(*)::text from campuses));
select pg_temp.ok('and it is in the log', (select count(*)::text from admin_audit_logs where admin_id = pg_temp.id('M') and target = 'Events' and details = 'status soon → on'), (select count(*)::text from campuses));
select pg_temp.ok('the fee stayed', (select string_agg(distinct fee::text, ',') from sections where section = 'events'), '1000');

begin;
\i launch_sections.sql
commit;
select pg_temp.ok('running it again leaves the admin''s choice', pg_temp.states(), 'events on, food soon, housing on, market on, roommates on, services soon, study on');
select pg_temp.ok('and it can go back to soon', pg_temp.try('M', 'select switch_section(''events'', false, ''fulafia'')') || ' ' || pg_temp.states(), '1 events soon, food soon, housing on, market on, roommates on, services soon, study on');
insert into campuses (id, name, is_active) values ('launchu', 'Launch U', false);
select pg_temp.ok('a new campus starts with three', (select string_agg(section, ',' order by section) from sections where campus_id = 'launchu' and status = 'on'), 'housing,market,roommates');
