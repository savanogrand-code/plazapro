-- As on the live server
create table reports (id uuid primary key default gen_random_uuid(), reporter_id uuid not null, target_id uuid not null, target_type text not null, reason text not null, description text, status text default 'pending', created_at timestamptz not null default now(), listing_id text, listing_type text, constraint unique_report unique (reporter_id, target_id), constraint reports_target_type_check check (target_type in ('user','listing','message')));
alter table reports enable row level security; grant all on reports to anon, authenticated;
create policy "Users submit reports" on reports for insert with check (auth.uid() = reporter_id);
create policy "Users can read their own submitted reports" on reports for select to authenticated using (auth.uid() = reporter_id or is_admin());
alter table admin_audit_logs add column if not exists target_user_id uuid;
alter table academic_materials add column if not exists course_title text, add column if not exists course_code text, add column if not exists campus_id text;
alter table event_tickets add column if not exists price_paid numeric;
-- O owner, R and Q reporters, M admin, N moderator
create or replace function pg_temp.id(p text) returns uuid language sql as $$ select ('c0000000-0000-0000-0000-00000000000' || case p when 'O' then 'a' when 'R' then 'b' when 'Q' then 'c' when 'M' then 'd' else 'e' end)::uuid $$;
insert into auth.users (id, email) select pg_temp.id(p), 'rep' || p || '@x.co' from unnest(array['O','R','Q','M','N']) p;
update profiles set full_name = 'Rep ' || right(id::text, 1), campus_id = 'fulafia', is_suspended = false, role = case id when pg_temp.id('M') then 'admin' when pg_temp.id('N') then 'moderator' else 'user' end, is_admin = id = pg_temp.id('M') where id::text like 'c0000000-%';
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got = want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
create or replace function pg_temp.try(p text, q text) returns text language plpgsql as $$ declare n int; r text; begin
  perform set_config('request.jwt.claim.sub', case when p = '' then '' else pg_temp.id(p)::text end, false);
  if p = '' then set local role anon; else set local role authenticated; end if;
  if q ~* '^select' then execute q into r; else execute q; get diagnostics n = row_count; r := n; end if; reset role; perform set_config('request.jwt.claim.sub', '', false); return coalesce(r, '');
  exception when others then reset role; perform set_config('request.jwt.claim.sub', '', false); return case when sqlstate = '42501' then 'refused' else 'no: ' || sqlerrm end; end $$;
create or replace function pg_temp.post(n int) returns uuid language sql as $$ select ('c0000000-0000-0000-0000-0000000000f' || n)::uuid $$;
create or replace function pg_temp.rep(p text, k text, i uuid, r text default 'scam', d text default null) returns text language sql volatile as $$ select pg_temp.try(p, format('select send_report(%L, %L, %L, %L)', k, i, r, d)) $$;
create or replace function pg_temp.dec(p text, k text, i uuid, a text, d text default 'Not allowed') returns text language sql volatile as $$ select pg_temp.try(p, format('select decide_report(%L, %L, %L, %L)', k, i, a, d)) $$;
set session_replication_role = replica;
insert into marketplace_listings (id, seller_id, title, description, category, photos, price, status, campus_id) values (pg_temp.post(1), pg_temp.id('O'), 'Fan', 'x', 'other', '{a}', 5, 'active', 'fulafia');
insert into listings (id, owner_id, title, photos, rent_amount, status, campus_id) values (pg_temp.post(2), pg_temp.id('O'), 'Room', '{a}', 5, 'active', 'fulafia');
insert into roommate_requests (id, user_id, status, campus_id) values (pg_temp.post(3), pg_temp.id('O'), 'active', 'fulafia');
insert into campus_services (id, provider_id, title, status, campus_id) values (pg_temp.post(4), pg_temp.id('O'), 'Barber', 'active', 'fulafia');
insert into kitchen_chefs (id, user_id, name, status, campus_id) values (pg_temp.post(5), pg_temp.id('O'), 'Pot', 'active', 'fulafia');
insert into campus_events (id, organizer_id, title, venue, event_date, is_free, regular_price, status, campus_id, attendees_count, banner_url) values (pg_temp.post(6), pg_temp.id('O'), 'Party', 'Hall', now() + interval '1 day', true, 0, 'active', 'fulafia', 0, '');
insert into academic_materials (id, course_code, course_title, uploader_id, is_verified, campus_id) values (pg_temp.post(7), 'MCB 1', 'Germs', pg_temp.id('O'), true, 'fulafia');
insert into reports (reporter_id, target_id, target_type, reason, status) values (pg_temp.id('Q'), gen_random_uuid(), 'listing', 'old', 'resolved');
set session_replication_role = origin;

\i reports.sql
\i reports.sql

select pg_temp.ok('visitors can''t report', pg_temp.rep('', 'market', pg_temp.post(1)), 'refused');
select pg_temp.ok('nobody writes to the table directly', pg_temp.try('R', format('insert into reports (reporter_id, target_id, target_type, reason) values (%L, %L, ''user'', ''x'')', pg_temp.id('R'), pg_temp.id('O'))), 'refused');
select pg_temp.ok('a report on a ' || k, pg_temp.rep('R', k, pg_temp.post(n)), '') from (values ('market', 1), ('housing', 2), ('roommates', 3), ('services', 4), ('food', 5), ('events', 6), ('study', 7)) v(k, n);
select pg_temp.ok('and on a person', pg_temp.rep('R', 'user', pg_temp.id('O'), 'rude'), '');
select pg_temp.ok('not on yourself or your own post', left(pg_temp.rep('O', 'user', pg_temp.id('O')), 10) || left(pg_temp.rep('O', 'market', pg_temp.post(1)), 10), 'no: You cano: You ca');
select pg_temp.ok('a made-up reason, kind or post is refused', (pg_temp.rep('R', 'market', pg_temp.post(1), 'x') like 'no: Choose%' and pg_temp.rep('R', 'cars', pg_temp.post(1)) like 'no: This is no longer%' and pg_temp.rep('R', 'market', gen_random_uuid()) like 'no: This is no longer%' and pg_temp.rep('R', 'market', pg_temp.post(1), null) like 'no: Choose%')::text, 'true');
select pg_temp.ok('something else needs words, not too many', (pg_temp.rep('R', 'market', pg_temp.post(1), 'other', '  ') like 'no: Tell us%' and pg_temp.rep('R', 'market', pg_temp.post(1), 'scam', repeat('x', 501)) like 'no: Keep it%')::text, 'true');
select pg_temp.rep('R', 'market', pg_temp.post(1), 'fake', 'Stolen photo'); select pg_temp.rep('Q', 'market', pg_temp.post(1));
select pg_temp.ok('reporting twice keeps one, the newest', (select count(*) || max(reason) from reports where reporter_id = pg_temp.id('R') and target_id = pg_temp.post(1)), '1fake');
select pg_temp.ok('staff hear once for each post', (select count(*)::text from notifications where user_id = pg_temp.id('N') and type = 'report' and body like 'Fan %'), '1');
select pg_temp.ok('the owner hears nothing and sees nothing', (select count(*)::text from notifications where user_id = pg_temp.id('O')) || pg_temp.try('O', 'select count(*) from reports') || pg_temp.try('O', 'select open_reports()'), '00refused');
select pg_temp.ok('each person sees only their own', pg_temp.try('Q', 'select count(*) from reports where reporter_id <> auth.uid()'), '0');
select pg_temp.ok('ten a day', (select count(*) filter (where r = '') || '/' || count(*) filter (where r like 'no: You''ve sent%') from (select pg_temp.rep('Q', 'user', p.id) r from (select id from profiles where id <> pg_temp.id('Q') and full_name is not null order by id::text like 'c0000000-%', id limit 12) p) z), '8/4');
delete from reports where reporter_id = pg_temp.id('Q') and target_type = 'user';

select pg_temp.ok('a moderator sees them, most reported first', pg_temp.try('N', 'select (r -> 0 ->> ''title'') || (r -> 0 ->> ''people'') || jsonb_array_length(r) || (r -> 0 -> ''said'' -> 1 ->> ''details'') from open_reports(''fulafia'') r'), 'Fan28Stolen photo');
select pg_temp.ok('another campus has none', pg_temp.try('N', 'select jsonb_array_length(open_reports(''unilag''))'), '0');
select pg_temp.ok('people can''t decide', pg_temp.dec('R', 'market', pg_temp.post(1), 'take_down') || pg_temp.dec('', 'market', pg_temp.post(1), 'take_down'), 'refusedrefused');
select pg_temp.ok('taking down needs a reason', left(pg_temp.dec('N', 'market', pg_temp.post(1), 'take_down', ' '), 13), 'no: Write the');
select pg_temp.ok('a moderator can''t suspend, and nothing changes', pg_temp.dec('N', 'market', pg_temp.post(1), 'suspend') || (select status from marketplace_listings where id = pg_temp.post(1)), 'refusedactive');
select pg_temp.ok('nothing wrong: it stays up', pg_temp.dec('N', 'housing', pg_temp.post(2), 'nothing', null), '');
select pg_temp.ok('and is closed', (select status from listings where id = pg_temp.post(2)) || (select status || outcome from reports where target_id = pg_temp.post(2)), 'activedismissednothing_wrong');
select pg_temp.ok('deciding twice is refused', left(pg_temp.dec('M', 'housing', pg_temp.post(2), 'take_down'), 11), 'no: Someone');
select pg_temp.rep('R', 'housing', pg_temp.post(2));
select pg_temp.ok('taken down by a moderator: ' || k, pg_temp.dec('N', k, pg_temp.post(n), 'take_down'), '') from (values ('market', 1), ('housing', 2), ('roommates', 3), ('services', 4), ('food', 5), ('events', 6)) v(k, n);
select pg_temp.ok('only an admin takes down a paper', pg_temp.dec('N', 'study', pg_temp.post(7), 'take_down') || pg_temp.dec('M', 'study', pg_temp.post(7), 'take_down'), 'refused');
select pg_temp.ok('all are down', (select status from marketplace_listings where id = pg_temp.post(1)) || (select status from listings where id = pg_temp.post(2)) || (select status from roommate_requests where id = pg_temp.post(3)) || (select status from campus_services where id = pg_temp.post(4)) || (select status from kitchen_chefs where id = pg_temp.post(5)) || (select status from campus_events where id = pg_temp.post(6)) || (select is_verified from academic_materials where id = pg_temp.post(7)), 'delisteddelistedrejectedrejectedarchivedrejectedfalse');
select pg_temp.ok('the owner can''t put it back: ' || t, (pg_temp.try('O', format('update %I set status = ''active'' where id = %L', t, pg_temp.post(n))) is not null and not exists (select 1 from (select status from marketplace_listings where id = pg_temp.post(n) union all select status from listings where id = pg_temp.post(n) union all select status from roommate_requests where id = pg_temp.post(n) union all select status from campus_services where id = pg_temp.post(n) union all select status from kitchen_chefs where id = pg_temp.post(n) union all select status from campus_events where id = pg_temp.post(n)) z where status = 'active'))::text, 'true') from (values ('marketplace_listings', 1), ('listings', 2), ('roommate_requests', 3), ('campus_services', 4), ('kitchen_chefs', 5), ('campus_events', 6)) v(t, n);
select pg_temp.ok('both reporters and the owner are told, without names', (select count(*)::text from notifications where title = 'We checked your report' and body like '%Fan%') || (select count(*) from notifications where user_id = pg_temp.id('O') and title = 'We took down Fan' and body = 'Not allowed') || (select count(*) from notifications where user_id = pg_temp.id('O') and (body || title) like '%Rep %'), '210');
select pg_temp.ok('an admin suspends', pg_temp.dec('M', 'user', pg_temp.id('O'), 'suspend'), '');
select pg_temp.ok('and it holds', (select is_suspended from profiles where id = pg_temp.id('O'))::text, 'true');
select pg_temp.ok('staff can''t be suspended from here', pg_temp.rep('R', 'user', pg_temp.id('N')) || pg_temp.dec('M', 'user', pg_temp.id('N'), 'suspend'), 'refused');
select pg_temp.ok('nor decide about themselves', pg_temp.dec('N', 'user', pg_temp.id('N'), 'nothing'), 'refused');
select pg_temp.ok('it is on record', (select count(*)::text from admin_audit_logs where action in ('Took down a reported post', 'Suspended a reported person', 'Report closed: nothing wrong')), '9');
set session_replication_role = replica; insert into marketplace_listings (id, seller_id, title, description, category, photos, price, status, campus_id) values (pg_temp.post(8), pg_temp.id('R'), 'Bag', 'x', 'other', '{a}', 5, 'active', 'fulafia'); set session_replication_role = origin;
select pg_temp.rep('Q', 'market', pg_temp.post(8)); delete from marketplace_listings where id = pg_temp.post(8);
select pg_temp.ok('a deleted post still shows, and can be closed', pg_temp.try('M', 'select string_agg((r ->> ''title'') || (r ->> ''gone''), '','') from jsonb_array_elements(open_reports()) r where r ->> ''kind'' = ''market''') || pg_temp.dec('M', 'market', pg_temp.post(8), 'nothing', null), 'Bagtrue');
