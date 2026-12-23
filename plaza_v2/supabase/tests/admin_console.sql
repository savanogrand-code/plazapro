-- Runs after reports.sql. The live bits this file leans on:
create table if not exists auth.sessions (id uuid default gen_random_uuid(), user_id uuid, created_at timestamptz default now(), refreshed_at timestamp);
create table if not exists auth.mfa_factors (id uuid default gen_random_uuid(), user_id uuid, status text);
create or replace function auth.jwt() returns jsonb language sql stable as $$ select coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb $$;
grant execute on function auth.jwt() to public;
alter table auth.users add column if not exists banned_until timestamptz, add column if not exists last_sign_in_at timestamptz;
do $$ declare r record; begin
  for r in select * from (values ('listings','boost_expires_at timestamptz'),('marketplace_listings','boost_expires_at timestamptz'),('campus_services','created_at timestamptz default now()'),('campus_events','created_at timestamptz default now()'),
    ('roommate_requests','created_at timestamptz default now()'),('roommate_requests','user_name text'),('roommate_requests','preferred_location text'),('roommate_requests','photos text[]'),('roommate_requests','budget_max int'),
    ('academic_materials','created_at timestamptz default now()'),('academic_materials','session_year text'),('academic_materials','level text'),('academic_materials','semester text'),('academic_materials','file_format text'),('academic_materials','file_size text'),
    ('academic_materials','file_hash text'),('academic_materials','content_text text'),('academic_materials','has_watermark boolean not null default false'),('academic_materials','paper jsonb'),('academic_materials','hidden_at timestamptz'),
    ('user_kyc','submitted_at timestamptz default now()'),('user_kyc','reviewed_at timestamptz'),('user_kyc','matric_number text'),('user_kyc','documents_deleted_at timestamptz'),
    ('listings','created_at timestamptz default now()'),('marketplace_listings','created_at timestamptz default now()'),('conversations','last_message_text text'),
    ('payments','channel text'),('payments','paid_at timestamptz'),('payments','created_at timestamptz default now()'),('payments','status text'),
    ('campuses','short_name text'),('campuses','code text'),('campuses','city text'),('campuses','state text'),('campuses','latitude float8'),('campuses','longitude float8'),('campuses','created_at timestamptz default now()'),
    ('reviews','reviewee_id uuid'),('reviews','created_at timestamptz default now()'),('kitchen_chefs','status text')) v(t, c)
  loop execute format('alter table public.%I add column if not exists %s', r.t, r.c); end loop; end $$;
create table if not exists campus_ambassadors (id uuid primary key default gen_random_uuid(), user_id uuid unique, campus_id text, referral_code text unique, commission_rate numeric, total_referrals int default 0, status text, created_at timestamptz default now());
create table if not exists campus_requests (id uuid primary key default gen_random_uuid(), campus_name text);
create table if not exists user_achievements (user_id uuid, badge_id text, unique (user_id, badge_id));
create or replace function is_moderator() returns boolean language sql stable security definer set search_path = public as $$ select exists (select 1 from profiles where id = auth.uid() and role in ('moderator','admin','super_admin')) $$;
create policy "Admins can insert audit logs" on admin_audit_logs for insert with check (is_admin());
grant all on admin_audit_logs, messages, conversations to authenticated;
do $$ declare p record; begin for p in select tablename t, policyname n from pg_policies where tablename in ('messages','conversations') loop execute format('drop policy %I on %I', p.n, p.t); end loop; end $$;
create policy "v" on conversations for select using (((auth.uid() = participant_1) or (auth.uid() = participant_2) or is_admin()));
create policy "v" on messages for select using (((exists (select 1 from conversations c where c.id = messages.conversation_id and (c.participant_1 = auth.uid() or c.participant_2 = auth.uid()))) or is_admin()));
create policy "d" on messages for delete using (((auth.uid() = sender_id) or is_admin()));
drop policy if exists "adm upd" on profiles; create policy "adm upd" on profiles for update using (is_admin()); create policy "adm del" on profiles for delete using (is_admin());

-- S super admin, M admin, N moderator, P Q people
create or replace function pg_temp.id(p text) returns uuid language sql as $$ select ('d7000000-0000-0000-0000-00000000000' || case p when 'S' then 'a' when 'M' then 'b' when 'N' then 'c' when 'P' then 'd' else 'e' end)::uuid $$;
insert into auth.users (id, email) select pg_temp.id(p), 'con' || p || '@x.co' from unnest(array['S','M','N','P','Q']) p;
update profiles set full_name = 'Con ' || right(id::text, 1), campus_id = 'fulafia', phone_number = case when right(id::text, 1) in ('d', 'e') then '+2348011112222' end, is_suspended = false,
  role = case right(id::text, 1) when 'a' then 'super_admin' when 'b' then 'admin' when 'c' then 'moderator' else 'student' end, is_admin = right(id::text, 1) in ('a', 'b') where id::text like 'd7000000-%';
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got = want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
create or replace function pg_temp.try(p text, q text, aal text default 'aal1') returns text language plpgsql as $$ declare n int; r text; begin
  perform set_config('plaza.logged', '', false); -- each request is its own transaction on the live server
  perform set_config('request.jwt.claims', format('{"aal":"%s","role":"authenticated"}', aal), false);
  perform set_config('request.jwt.claim.sub', case when p = '' then '' else pg_temp.id(p)::text end, false);
  if p = '' then set local role anon; else set local role authenticated; end if;
  if q ~* '^select' then execute q into r; else execute q; get diagnostics n = row_count; r := n; end if; reset role; perform set_config('request.jwt.claim.sub', '', false); perform set_config('request.jwt.claims', '', false); return coalesce(r, '');
  exception when others then reset role; perform set_config('request.jwt.claim.sub', '', false); perform set_config('request.jwt.claims', '', false); return case when sqlstate = '42501' then 'refused' else 'no: ' || sqlerrm end; end $$;
create or replace function pg_temp.see(q text) returns text language plpgsql volatile as $$ declare r text; begin execute q into r; return r; end $$; -- a fresh look, after the call before it
create or replace function pg_temp.post(n int) returns uuid language sql as $$ select ('d7000000-0000-0000-0000-0000000000f' || n)::uuid $$;
set session_replication_role = replica;
insert into marketplace_listings (id, seller_id, title, description, category, photos, price, status, campus_id) values (pg_temp.post(1), pg_temp.id('P'), 'Con fan', 'x', 'other', '{a}', 5, 'active', 'fulafia');
insert into listings (id, owner_id, title, photos, rent_amount, status, campus_id) values (pg_temp.post(2), pg_temp.id('P'), 'Con room', '{a}', 5, 'active', 'fulafia');
insert into academic_materials (id, course_code, course_title, uploader_id, is_verified, campus_id) values (pg_temp.post(7), 'CON 1', 'Germs', pg_temp.id('P'), false, 'fulafia'), (pg_temp.post(8), 'CON 2', 'Bad', pg_temp.id('P'), false, 'fulafia');
insert into conversations (id, participant_1, participant_2) values (pg_temp.post(9), pg_temp.id('P'), pg_temp.id('Q'));
insert into messages (conversation_id, sender_id, content) values (pg_temp.post(9), pg_temp.id('P'), 'private words');
insert into user_kyc (user_id, status, kind, matric_number, student_id_url) values (pg_temp.id('P'), 'pending', 'student', 'CON/1', 'a.jpg');
set session_replication_role = origin;
select pg_temp.ok('before: an admin can make themselves super admin', pg_temp.try('M', format('update profiles set role = ''super_admin'' where id = %L', pg_temp.id('M'))), '1');
set session_replication_role = replica; update profiles set role = 'admin' where id = pg_temp.id('M'); set session_replication_role = origin;
select pg_temp.ok('before: an admin reads private chats', pg_temp.try('M', 'select count(*) > 0 from messages'), 'true');

\i admin_console.sql
\i admin_console.sql

select pg_temp.ok('closed: an admin can''t raise themselves', pg_temp.try('M', format('update profiles set role = ''super_admin'' where id = %L', pg_temp.id('M'))), 'refused');
select pg_temp.ok('nor make staff, suspend or delete by hand', pg_temp.try('M', format('update profiles set role = ''moderator'' where id = %L', pg_temp.id('Q'))) || pg_temp.try('M', format('update profiles set is_suspended = true where id = %L', pg_temp.id('Q'))) || pg_temp.try('M', format('delete from profiles where id = %L', pg_temp.id('Q'))), 'refusedrefusedrefused');
select pg_temp.ok('nor read or delete private chats', pg_temp.try('M', 'select count(*) from messages') || pg_temp.try('M', 'select count(*) from conversations') || pg_temp.try('M', 'delete from messages'), '000');
select pg_temp.ok('the people in a chat still can', pg_temp.try('P', 'select count(*) from messages') || pg_temp.try('Q', 'select count(*) from messages'), '11');
select pg_temp.ok('nobody writes or clears the log', pg_temp.try('M', 'insert into admin_audit_logs (action) values (''x'')') || pg_temp.try('S', 'delete from admin_audit_logs') || pg_temp.try('S', 'update admin_audit_logs set action = ''x'''), 'refusedrefusedrefused');
select pg_temp.ok('the console schema is closed', pg_temp.try('S', 'select count(*) from console.notes') || pg_temp.try('', 'select count(*) from console.posts'), 'refusedrefused');

-- Every screen, for everyone
create temp table screens (call text, mods boolean);
insert into screens values ('console_waiting()', true), ('console_desk()', true), ('console_home()', true), ('console_watch()', true), ('console_people()', true), (format('console_person(%L)', pg_temp.id('P')), true), ('console_posts()', true),
  (format('console_post(''market'', %L)', pg_temp.post(1)), true), ('console_find(''con'')', true), ('console_money()', false), ('console_controls()', false), ('console_team()', false), ('console_log()', false), ('console_health()', false), ('console_audience(null, ''everyone'')', false), (format('console_chats(%L)', pg_temp.id('Q')), null);
select pg_temp.ok('admin opens ' || call, (r not in ('', 'refused') and r not like 'no: %')::text || case when r like 'no: %' then r else '' end, 'true') from (select call, pg_temp.try('M', 'select ' || call) r from screens where mods is not null) z;
select pg_temp.ok('moderator: ' || call, (r <> 'refused')::text, mods::text) from (select call, mods, pg_temp.try('N', 'select ' || call) r from screens where mods is not null) z;
select pg_temp.ok('nobody else: ' || call, pg_temp.try('P', 'select ' || call) || pg_temp.try('', 'select ' || call), 'refusedrefused') from screens;
select pg_temp.ok('for one campus too', count(*)::text, '7') from (select pg_temp.try('M', 'select ' || replace(c, '()', '(''fulafia'')')) r from unnest(array['console_waiting()','console_desk()','console_home()','console_watch()','console_people()','console_posts()','console_money()']) c) z where r like '{%' or r like '[%';
select pg_temp.ok('console_me is empty for other people', pg_temp.try('P', 'select console_me()'), '');
select pg_temp.ok('a moderator doesn''t see phones or emails', pg_temp.try('N', format('select console_person(%L)', pg_temp.id('P'))) ~ '2348011112222|conP@|CON/1' || '' || (pg_temp.try('N', 'select console_people(p_q => ''2348011112222'')') = '[]'), 'falsetrue');
select pg_temp.ok('the desk has the ID and both papers', pg_temp.try('M', $q$select (count(*) filter (where e->>'type' = 'id' and e->'data'->>'matric' = 'CON/1')) || '/' || count(*) filter (where e->>'type' = 'paper' and e->'data'->>'title' like 'CON%') from jsonb_array_elements(console_desk()) e$q$), '1/2');
select pg_temp.ok('and warns about a shared phone', pg_temp.try('M', $q$select bool_or(e->'data'->'warnings' ? 'Another account uses the same phone number.') from jsonb_array_elements(console_desk()) e$q$), 'true');
select pg_temp.ok('the counts match the desk', pg_temp.try('M', $q$select (console_waiting()->>'id')::int = count(*) filter (where e->>'type'='id') and (console_waiting()->>'paper')::int = count(*) filter (where e->>'type'='paper') and (console_waiting()->>'report')::int = count(*) filter (where e->>'type'='report') from jsonb_array_elements(console_desk()) e$q$), 'true');
select pg_temp.ok('search treats % as a letter', pg_temp.try('M', 'select console_people(p_q => ''%'')'), '[]');
select pg_temp.ok('paging misses and repeats nobody', pg_temp.try('M', $q$select (select count(*) from jsonb_array_elements(console_people()) e where (e->>'id')::uuid in (select (f->>'id')::uuid from jsonb_array_elements(console_people(p_before => (select (console_people()->3->>'created_at')::timestamptz), p_before_id => (select (console_people()->3->>'id')::uuid))) f)) = least((select count(*) from profiles), 50) - 4$q$), 'true');

-- Second step
insert into auth.mfa_factors (user_id, status) values (pg_temp.id('M'), 'verified');
select pg_temp.ok('with a second step set up, a password alone opens nothing', pg_temp.try('M', 'select console_home()') || pg_temp.try('M', 'select is_admin()') || pg_temp.try('M', $q$select console_me()->>'ok'$q$), 'refusedfalsefalse');
select pg_temp.ok('after the code it does', (pg_temp.try('M', 'select console_home()', 'aal2') like '{%')::text || pg_temp.try('M', 'select is_admin()', 'aal2'), 'truetrue');
select pg_temp.ok('requiring it for all needs your own first, and is the super admin''s call', left(pg_temp.try('S', 'select console_two_step_for_all(true)'), 14) || pg_temp.try('M', 'select console_two_step_for_all(true)', 'aal2'), 'no: Set up yourefused');
select pg_temp.ok('then the whole team needs it', pg_temp.try('S', 'select console_two_step_for_all(true)', 'aal2') || pg_temp.try('N', 'select console_home()'), 'refused');
select pg_temp.try('S', 'select console_two_step_for_all(false)', 'aal2');
select pg_temp.ok('a lost phone is reset by the super admin only', pg_temp.try('M', format('select console_reset_two_step(%L)', pg_temp.id('N')), 'aal2') || pg_temp.try('S', format('select console_reset_two_step(%L)', pg_temp.id('M'))) || pg_temp.try('M', 'select is_admin()'), 'refusedtrue');

-- Posts
create or replace function pg_temp.act(p text, a text, r text default 'Not allowed') returns text language sql volatile as $$ select pg_temp.try(p, format('select console_act(jsonb_build_array(jsonb_build_object(''kind'',''market'',''id'',%L), jsonb_build_object(''kind'',''housing'',''id'',%L)), %L, %L)', pg_temp.post(1), pg_temp.post(2), a, r)) $$;
select pg_temp.ok('taking down needs staff and a reason', pg_temp.act('P', 'take_down') || left(pg_temp.act('N', 'take_down', ' '), 13), 'refusedno: Write the');
select pg_temp.ok('two at once, then nothing left to do', pg_temp.act('N', 'take_down') || pg_temp.act('N', 'take_down'), '20');
select pg_temp.ok('both are down, told and logged once', (select string_agg(status, '') from (select status from listings where id = pg_temp.post(2) union all select status from marketplace_listings where id = pg_temp.post(1)) z) || pg_temp.see($s$select count(*) from notifications where user_id = pg_temp.id('P') and title like 'We took down Con%'$s$) || pg_temp.see($s$select count(*) from admin_audit_logs where target_id in (pg_temp.post(1), pg_temp.post(2))$s$), 'delisteddelisted22');
select pg_temp.ok('only an admin puts them back', pg_temp.act('N', 'restore') || pg_temp.act('M', 'restore') || pg_temp.see($s$select status from listings where id = pg_temp.post(2)$s$), 'refused2active');

-- People
select pg_temp.ok('suspending is for admins, never of staff', pg_temp.try('N', format('select console_suspend(%L, true, ''x'')', pg_temp.id('P'))) || pg_temp.try('M', format('select console_suspend(%L, true, ''x'')', pg_temp.id('N'))), 'refusedrefused');
insert into auth.sessions (user_id) values (pg_temp.id('P'));
select pg_temp.ok('suspend, hide posts and lock out', pg_temp.try('M', format('select console_suspend(%L, true, ''Scam'', true, true)', pg_temp.id('P'))) || pg_temp.see($s$select is_suspended from profiles where id = pg_temp.id('P')$s$) || pg_temp.see($s$select status from marketplace_listings where id = pg_temp.post(1)$s$) || pg_temp.see($s$select banned_until > now() from auth.users where id = pg_temp.id('P')$s$) || pg_temp.see($s$select count(*) from auth.sessions where user_id = pg_temp.id('P')$s$), 'truedelistedtrue0');
select pg_temp.ok('and undo', pg_temp.try('M', format('select console_suspend(%L, false)', pg_temp.id('P'))) || pg_temp.see($s$select is_suspended from profiles where id = pg_temp.id('P')$s$) || pg_temp.see($s$select banned_until is null from auth.users where id = pg_temp.id('P')$s$), 'falsetrue');
select pg_temp.ok('a suspended admin is nobody', (select set_config('session_replication_role', 'replica', false)) || '', 'replica'); update profiles set is_suspended = true where id = pg_temp.id('M');
select pg_temp.ok('  nothing opens', pg_temp.try('M', 'select console_home()') || pg_temp.try('M', 'select is_admin()') || pg_temp.try('M', 'select console_me()'), 'refusedfalse');
update profiles set is_suspended = false where id = pg_temp.id('M'); set session_replication_role = origin;
select pg_temp.ok('notes and edits', pg_temp.try('N', format('select console_note(%L, ''Called them'')', pg_temp.id('P'))) || pg_temp.try('M', format('select console_edit_person(%L, ''Con New'', ''fulafia'', ''both'')', pg_temp.id('P'))) || pg_temp.see($s$select full_name || role from profiles where id = pg_temp.id('P')$s$), 'Con Newboth');
select pg_temp.ok('an edit can''t make staff', pg_temp.try('S', format('select console_edit_person(%L, ''Con New'', ''fulafia'', ''admin'')', pg_temp.id('P'))), 'refused');

-- Chats
select pg_temp.ok('nobody reported them: chats stay shut', pg_temp.try('M', format('select console_chats(%L)', pg_temp.id('P'))) || pg_temp.try('M', format('select console_read_chat(%L, %L, ''Because I want to'')', pg_temp.post(9), pg_temp.id('P'))), 'refusedrefused');
insert into reports (reporter_id, target_id, target_type, reason, owner_id) values (pg_temp.id('Q'), pg_temp.id('P'), 'user', 'rude', pg_temp.id('P'));
select pg_temp.ok('reported: needs a real reason, never a moderator', left(pg_temp.try('M', format('select console_read_chat(%L, %L, ''x'')', pg_temp.post(9), pg_temp.id('P'))), 10) || pg_temp.try('N', format('select console_read_chat(%L, %L, ''Because I want to'')', pg_temp.post(9), pg_temp.id('P'))), 'no: Say whrefused');
select pg_temp.ok('then it opens and is logged', pg_temp.try('M', format('select console_read_chat(%L, %L, ''Checking the rude report'')->0->>''text''', pg_temp.post(9), pg_temp.id('P'))) || pg_temp.see($s$select count(*) from admin_audit_logs where action = 'Read a private chat' and details like 'Checking%'$s$), 'private words1');

-- Decisions
select pg_temp.ok('an ID: refusing needs a reason', left(pg_temp.try('M', format('select console_decide_id(%L, false)', pg_temp.id('P'))), 9), 'no: Write');
select pg_temp.ok('verified, badge given', pg_temp.try('M', format('select console_decide_id(%L, true)', pg_temp.id('P'))) || pg_temp.see($s$select status from user_kyc where user_id = pg_temp.id('P')$s$) || pg_temp.see($s$select count(*) from user_achievements where user_id = pg_temp.id('P')$s$), 'verified1');
select pg_temp.ok('a paper goes in, another is refused', pg_temp.try('N', format('select console_decide_paper(%L, ''{}'')', pg_temp.post(7))) || pg_temp.try('M', format('select console_decide_paper(%L, ''{"course_code":"con 9"}'')', pg_temp.post(7))) || pg_temp.try('M', format('select console_decide_paper(%L, null, ''Too blurry'')', pg_temp.post(8))) || pg_temp.see($s$select string_agg(course_code || is_verified, '') from academic_materials where id in (pg_temp.post(7), pg_temp.post(8))$s$), 'refusedCON 9true');
select pg_temp.ok('  not twice', left(pg_temp.try('M', format('select console_decide_paper(%L, ''{}'')', pg_temp.post(7))), 11), 'no: Someone');

-- Messages, campuses, team, ambassadors
select pg_temp.ok('a message reaches exactly who it said', (pg_temp.try('M', $q$select console_send('fulafia', 'staff', null, 'Hello team', 'Good work', '/home', console_audience('fulafia', 'staff')) = console_audience('fulafia', 'staff')$q$)) || (select count(*) from notifications where title = 'Hello team' and user_id = pg_temp.id('P')), 'true0');
select pg_temp.ok('not twice, not to more than shown, not to a web link', left(pg_temp.try('M', $q$select console_send('fulafia', 'staff', null, 'Hello team', 'Good work', '', 99)$q$), 12) || left(pg_temp.try('M', $q$select console_send(null, 'everyone', null, 'Hello all', 'Good work', '', 1)$q$), 12) || left(pg_temp.try('M', $q$select console_send(null, 'staff', null, 'Hello x', 'Good work', 'https://x.co', 99)$q$), 10), 'no: You justno: This wouno: Choose');
select pg_temp.ok('a campus is added closed, then opened', pg_temp.try('M', $q$select console_add_campus('Con University', 'CONU', 'Jos', 'Plateau', 9.9, 8.9)$q$) || pg_temp.try('M', $q$select console_campus('conu', true)$q$) || pg_temp.see($s$select is_active from campuses where id = 'conu'$s$), 'true');
select pg_temp.ok('closing every campus is refused', bool_or(r like 'no: At least%')::text, 'true') from (select pg_temp.try('M', format('select console_campus(%L, false)', c.id)) r from (select id from campuses order by id) c) z;
select pg_temp.ok('only the super admin changes the team, never themselves', pg_temp.try('M', format('select console_role(%L, ''admin'')', pg_temp.id('Q'))) || pg_temp.try('S', format('select console_role(%L, ''moderator'')', pg_temp.id('S'))) || pg_temp.try('S', format('select console_role(%L, ''moderator'')', pg_temp.id('Q'))) || pg_temp.see($s$select role from profiles where id = pg_temp.id('Q')$s$), 'refusedrefusedmoderator');
select pg_temp.ok('a new admin works, a removed one doesn''t', pg_temp.try('S', format('select console_role(%L, ''admin'')', pg_temp.id('Q'))) || pg_temp.try('Q', 'select is_admin()') || pg_temp.try('S', format('select console_role(%L, null)', pg_temp.id('Q'))) || pg_temp.try('Q', 'select is_admin()'), 'truefalse');
select pg_temp.ok('ambassador', pg_temp.try('M', format('select console_ambassador(%L, ''jef10'', 10, ''active'')', pg_temp.id('Q'))) || pg_temp.see($s$select referral_code || commission_rate from campus_ambassadors where user_id = pg_temp.id('Q')$s$), 'JEF100.100');
select pg_temp.ok('every action above is in the log under a name', (select count(*) > 15 and bool_and(admin_name is not null) from admin_audit_logs where admin_id in (pg_temp.id('S'), pg_temp.id('M'), pg_temp.id('N')))::text, 'true');
