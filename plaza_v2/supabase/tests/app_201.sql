-- Runs after admin_console.sql. The live bits this file leans on:
create table if not exists blocked_users (id uuid primary key default gen_random_uuid(), blocker_id uuid not null, blocked_id uuid not null, created_at timestamptz default now(), unique (blocker_id, blocked_id));
alter table blocked_users enable row level security; grant all on blocked_users to authenticated; create policy "own201" on blocked_users for all using (auth.uid() = blocker_id);
create table if not exists collections (id uuid default gen_random_uuid(), user_id uuid, name text); create table if not exists funnel_events (id uuid default gen_random_uuid(), user_id uuid);
create table if not exists favorites (id uuid default gen_random_uuid(), user_id uuid);
create table if not exists transactions (id uuid default gen_random_uuid(), buyer_id uuid, seller_id uuid, buyer_name text, seller_name text);
do $$ declare r record; begin
  for r in select * from (values ('campus_requests','user_id uuid'),('messages','media_url text'),('campus_services','portfolio_photos text[]'),('campus_events','organizer_name text'),('campus_events','organizer_avatar text'),('kitchen_chefs','banner_url text'),('kitchen_chefs','logo_url text'),
    ('food_items','photo_url text'),('academic_materials','uploader_name text'),('academic_materials','file_url text'),('reviews','comment text'),('conversations','last_message_sender_id uuid'),('event_tickets','user_name text'),('transactions','buyer_id uuid'),('transactions','seller_id uuid'),('transactions','buyer_name text'),('transactions','seller_name text'),
    ('listings','featured_until timestamptz'),('marketplace_listings','featured_until timestamptz'),('roommate_requests','featured_until timestamptz'),('profiles','phone text')) v(t, c)
  loop execute format('alter table public.%I add column if not exists %s', r.t, r.c); end loop; end $$;
grant usage on schema public to authenticated, anon; grant all on conversations, messages, roommate_handshakes, roommate_requests, listings, marketplace_listings, notifications to authenticated;

-- P owner, Q and R other people, O organizer, S super admin, N suspended
create or replace function pg_temp.id(p text) returns uuid language sql as $$ select ('e2010000-0000-0000-0000-00000000000' || case p when 'P' then 'a' when 'Q' then 'b' when 'R' then 'c' when 'O' then 'd' when 'S' then 'e' else 'f' end)::uuid $$;
create or replace function pg_temp.post(n int) returns uuid language sql as $$ select ('e2010000-0000-0000-0000-0000000000f' || n)::uuid $$;
update campuses set is_active = true where id = 'fulafia';
insert into auth.users (id, email) select pg_temp.id(p), 'app' || p || '@x.co' from unnest(array['P','Q','R','O','S','N']) p;
set session_replication_role = replica;
insert into profiles (id, full_name) select pg_temp.id(p), '' from unnest(array['P','Q','R','O','S','N']) p on conflict (id) do nothing;
update profiles set full_name = 'App ' || right(id::text, 1), campus_id = 'fulafia', phone_number = '+2348099998888', is_suspended = id = pg_temp.id('N'), is_admin = id = pg_temp.id('S'), role = case when id = pg_temp.id('S') then 'super_admin' else 'student' end where id::text like 'e2010000-%';
set session_replication_role = origin;
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got = want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
create or replace function pg_temp.see(q text) returns text language plpgsql volatile as $$ declare r text; begin execute q into r; return r; end $$;
create or replace function pg_temp.try(p text, q text) returns text language plpgsql as $$ declare n int; r text; begin
  perform set_config('request.jwt.claims', '{"aal":"aal2","role":"authenticated"}', false);
  perform set_config('request.jwt.claim.sub', case when p = '' then '' else pg_temp.id(p)::text end, false);
  if p = '' then set local role anon; else set local role authenticated; end if;
  if q ~* '^select' then execute q into r; else execute q; get diagnostics n = row_count; r := n; end if; reset role; perform set_config('request.jwt.claim.sub', '', false); perform set_config('request.jwt.claims', '', false); return coalesce(r, '');
  exception when others then reset role; perform set_config('request.jwt.claim.sub', '', false); perform set_config('request.jwt.claims', '', false); return case when sqlstate = '42501' then 'refused' else 'no: ' || sqlerrm end; end $$;
create or replace function pg_temp.msg(p text, c int, t text) returns text language sql volatile as $$ select pg_temp.try(p, format('insert into messages (conversation_id, sender_id, content) values (%L, %L, %L)', pg_temp.post(c), pg_temp.id(p), t)) $$;
drop policy if exists "s201" on messages; create policy "s201" on messages for insert with check (auth.uid() = sender_id);
drop policy if exists "i201" on conversations; create policy "i201" on conversations for insert with check (auth.uid() in (participant_1, participant_2)); create policy "u201" on conversations for update using (auth.uid() in (participant_1, participant_2));

\i app_201.sql
\i app_201.sql

-- Blocking
insert into conversations (id, participant_1, participant_2) values (pg_temp.post(1), pg_temp.id('P'), pg_temp.id('Q'));
set session_replication_role = replica;
insert into roommate_requests (id, user_id, status, campus_id) values (pg_temp.post(2), pg_temp.id('P'), 'active', 'fulafia');
insert into roommate_handshakes (request_id, sender_id, receiver_id, status) values (pg_temp.post(2), pg_temp.id('Q'), pg_temp.id('P'), 'accepted');
set session_replication_role = origin;
select pg_temp.ok('people in a chat can write', pg_temp.msg('Q', 1, 'hello there'), '1');
select pg_temp.ok('and see each other''s number', pg_temp.try('Q', format('select get_contact_phone(%L)', pg_temp.id('P'))), '+2348099998888');
select pg_temp.ok('nobody blocks themselves', pg_temp.try('P', format('select block_person(%L, true)', pg_temp.id('P'))), 'no: You can''t block yourself.');
select pg_temp.ok('visitors can''t block', pg_temp.try('', format('select block_person(%L, true)', pg_temp.id('P'))), 'refused');
select pg_temp.ok('P blocks Q', pg_temp.try('P', format('select block_person(%L, true)', pg_temp.id('Q'))), '');
select pg_temp.ok('twice is fine', pg_temp.try('P', format('select block_person(%L, true)', pg_temp.id('Q'))), '');
select pg_temp.ok('Q can''t write to P', pg_temp.msg('Q', 1, 'why'), 'no: You can''t contact this person.');
select pg_temp.ok('P is told to unblock first', pg_temp.msg('P', 1, 'hi'), 'no: You blocked this person. Unblock them first.');
select pg_temp.ok('nor start a new chat', pg_temp.try('Q', format('insert into conversations (participant_1, participant_2) values (%L, %L)', pg_temp.id('P'), pg_temp.id('Q'))), 'no: You can''t contact this person.');
select pg_temp.ok('nor ask to be roommates', pg_temp.try('Q', format('insert into roommate_handshakes (request_id, sender_id, receiver_id, status) values (%L, %L, %L, ''pending'')', pg_temp.post(2), pg_temp.id('Q'), pg_temp.id('P'))), 'no: You can''t contact this person.');
select pg_temp.ok('the number is private again', pg_temp.try('Q', format('select get_contact_phone(%L)', pg_temp.id('P'))), '');
select pg_temp.ok('old roommate requests ended', pg_temp.see(format('select count(*) from roommate_handshakes where receiver_id = %L', pg_temp.id('P'))), '0');
select pg_temp.ok('Q can''t see who blocked them', pg_temp.try('Q', 'select count(*) from blocked_users'), '0');
select pg_temp.ok('nor ask the server', pg_temp.try('Q', format('select block_problem(%L, %L)', pg_temp.id('P'), pg_temp.id('Q'))), 'refused');
select pg_temp.ok('nor swap the people in a chat', pg_temp.try('Q', format('update conversations set participant_1 = %L where id = %L', pg_temp.id('R'), pg_temp.post(1))), 'refused');
select pg_temp.ok('Q can still write to others', pg_temp.try('Q', format('insert into conversations (id, participant_1, participant_2) values (%L, %L, %L)', pg_temp.post(3), pg_temp.id('R'), pg_temp.id('Q'))) || pg_temp.msg('Q', 3, 'hi R'), '11');
select pg_temp.ok('unblocked', pg_temp.try('P', format('select block_person(%L, false)', pg_temp.id('Q'))) || pg_temp.msg('Q', 1, 'thank you'), '1');

-- Alerts
select pg_temp.ok('alert: ' || t, chat_preview(t), w) from (values ('hello', 'hello'), ('[OFFER:15000]', 'Offered ₦15,000'), ('[OFFER:₦15,000.00]', 'Offered ₦15,000'), ('[OFFER:abc]', 'Made an offer'), ('[AUDIO:https://x]', 'Sent a voice note'), ('[MEDIA:https://x]', 'Sent a picture'), ('[MEETUP:Gate]', 'Suggested a place to meet'), ('[INQUIRY:housing|1|a', 'Asked about a listing'), ('[SAFETY_FLAG] pay me', 'pay me')) v(t, w);
select pg_temp.ok('one push trigger for new and one for repeated messages', (select count(*) from pg_trigger where tgrelid = 'notifications'::regclass and tgfoid = 'trg_push_notification'::regproc)::text, '2');

-- Crash reports
select pg_temp.ok('anyone can report a crash', pg_temp.try('', $q$select report_fault('2.0.1+21', 'android', '/chats/e2010000-0000-0000-0000-0000000000f1?x=1', 'Bad state: ada@x.co +234 809 999 8888', E'#0 a\n#1 b')$q$), '');
select pg_temp.ok('private details are cut out', (select error || ' ' || screen from app_faults), 'Bad state: <email> <number> /chats/<id>');
select pg_temp.ok('the same crash is counted, not repeated', pg_temp.try('Q', $q$select report_fault('2.0.1+21', 'android', '/', 'Bad state: ada@x.co +234 809 999 8888', E'#0 a\n#1 b')$q$) || pg_temp.see('select count(*) || ''/'' || max(times) from app_faults'), '1/2');
select pg_temp.ok('a flood stops', (select count(pg_temp.try('', format($q$select report_fault('2.0.1', 'android', '/', 'E%s', '#0 %s')$q$, chr(65 + i % 26), md5(i::text)))) from generate_series(1, 90) i)::text || pg_temp.see('select '' '' || count(*) from app_faults'), '90 60');
select pg_temp.ok('people can''t read them', pg_temp.try('Q', 'select count(*) from app_faults') || pg_temp.try('Q', 'select console_faults()'), 'refusedrefused');
select pg_temp.ok('admins can', pg_temp.try('S', 'select jsonb_array_length(console_faults())'), '50');
select pg_temp.ok('and mark one as fixed', pg_temp.try('S', 'select console_fault_fixed((select console_faults()->0->>''id''))') || pg_temp.see('select count(*) from app_faults where fixed_at is not null'), '1');

-- Still available?
set session_replication_role = replica;
update marketplace_listings set created_at = now(); update listings set created_at = now(); update roommate_requests set created_at = now();
insert into marketplace_listings (id, seller_id, title, description, category, photos, price, status, campus_id, created_at, featured_until) values
  (pg_temp.post(4), pg_temp.id('P'), 'Old fan', 'x', 'other', '{https://res.cloudinary.com/x/image/upload/v1/plaza/marketplace/1.jpg}', 5, 'active', 'fulafia', now() - interval '60 days', null),
  (pg_temp.post(5), pg_temp.id('P'), 'Boosted', 'x', 'other', '{a}', 5, 'active', 'fulafia', now() - interval '60 days', now() + interval '3 days'),
  (pg_temp.post(6), pg_temp.id('P'), 'New', 'x', 'other', '{a}', 5, 'active', 'fulafia', now(), null);
insert into listings (id, owner_id, title, photos, rent_amount, status, campus_id, created_at) values (pg_temp.post(7), pg_temp.id('P'), 'Old room', '{a}', 5, 'active', 'fulafia', now() - interval '31 days');
update roommate_requests set created_at = now() - interval '40 days' where id = pg_temp.post(2);
set session_replication_role = origin;
delete from notifications;
select pg_temp.ok('nobody starts the check by hand', pg_temp.try('P', 'select check_old_posts(14)'), 'refused');
select pg_temp.ok('old posts are asked about, not new or boosted ones', check_old_posts(14)::text, '{"asked": 3, "hidden": 0}');
select pg_temp.ok('in one alert', pg_temp.see('select count(*) || '' '' || max(body) from notifications'), '1 3 of your posts are over a month old. Tell us within 14 days or we''ll hide them.');
select pg_temp.ok('and only once', check_old_posts(14)::text, '{"asked": 0, "hidden": 0}');
select pg_temp.ok('the owner sees the three', pg_temp.try('P', 'select count(*) from my_post_checks()'), '3');
select pg_temp.ok('nobody else does', pg_temp.try('Q', 'select count(*) from my_post_checks()'), '0');
select pg_temp.ok('nobody else can answer', pg_temp.try('Q', format('select answer_post_check(''market'', %L, false)', pg_temp.post(4))), 'no: This post has changed. Refresh and try again.');
select pg_temp.ok('yes keeps it up', pg_temp.try('P', format('select answer_post_check(''market'', %L, true)', pg_temp.post(4))) || pg_temp.see(format('select status from marketplace_listings where id = %L', pg_temp.post(4))) || pg_temp.try('P', 'select count(*) from my_post_checks()'), 'active2');
select pg_temp.ok('and isn''t asked again tomorrow', check_old_posts(14)::text, '{"asked": 0, "hidden": 0}');
update post_checks set asked_at = now() - interval '15 days' where asked_at is not null;
select pg_temp.ok('nothing is hidden while hiding is off', plaza_nightly() ->> 'hidden', '0');
select pg_temp.ok('only admins switch it on', pg_temp.try('P', 'select console_post_checks(14)'), 'refused');
select pg_temp.ok('switching it on', pg_temp.try('S', 'select console_post_checks(14)->>''hide_after'''), '14');
select pg_temp.ok('gives everyone the full time first', plaza_nightly() ->> 'hidden', '0');
update post_checks set asked_at = now() - interval '15 days' where asked_at is not null;
select pg_temp.ok('no answer hides them', check_old_posts(14)::text, '{"asked": 0, "hidden": 2}');
select pg_temp.ok('really', pg_temp.see(format('select (select status from listings where id = %L) || (select status from roommate_requests where id = %L)', pg_temp.post(7), pg_temp.post(2))), 'archivedclosed');
select pg_temp.ok('and they stay listed for the owner', pg_temp.try('P', 'select count(*) from my_post_checks() where hidden_at is not null'), '2');
select pg_temp.ok('hidden ones aren''t asked again', check_old_posts(14)::text, '{"asked": 0, "hidden": 0}');
update sections set status = 'on', who_post = 'everyone' where campus_id = 'fulafia' and section in ('housing', 'roommates');
select pg_temp.ok('one tap puts them back', pg_temp.try('P', format('select answer_post_check(''roommates'', %L, true)', pg_temp.post(2))) || pg_temp.try('P', format('select answer_post_check(''housing'', %L, true)', pg_temp.post(7))) || pg_temp.see(format('select (select status from listings where id = %L) || (select status from roommate_requests where id = %L)', pg_temp.post(7), pg_temp.post(2))) || pg_temp.try('P', 'select count(*) from my_post_checks()'), 'activeactive0');
update marketplace_listings set status = 'delisted' where id = pg_temp.post(6);
select pg_temp.ok('a post our team removed can''t come back this way', pg_temp.try('P', format('select answer_post_check(''market'', %L, true)', pg_temp.post(6))), 'no: This post has changed. Refresh and try again.');
select pg_temp.ok('gone closes it', pg_temp.try('P', format('select answer_post_check(''housing'', %L, false)', pg_temp.post(7))) || pg_temp.see(format('select status from listings where id = %L', pg_temp.post(7))), 'rented');

-- Deleting your account
insert into messages (conversation_id, sender_id, content) values (pg_temp.post(1), pg_temp.id('P'), '[AUDIO:https://x/a.m4a]'), (pg_temp.post(1), pg_temp.id('P'), 'plain words');
insert into storage.objects (bucket_id, name, owner, owner_id) values ('avatars', pg_temp.id('P') || '-1.jpg', null, null), ('verification-docs', pg_temp.id('P') || '/nin-1.jpg', pg_temp.id('P'), pg_temp.id('P')::text), ('academic-docs', 'keep-201.pdf', pg_temp.id('P'), pg_temp.id('P')::text), ('avatars', pg_temp.id('Q') || '-1.jpg', pg_temp.id('Q'), pg_temp.id('Q')::text);
set session_replication_role = replica;
insert into academic_materials (id, course_code, uploader_id, uploader_name, is_verified, campus_id, file_url) values (pg_temp.post(8), 'APP 1', pg_temp.id('P'), 'App a', true, 'fulafia', 'https://x/academic-docs/keep-201.pdf');
insert into campus_events (id, organizer_id, title, venue, event_date, is_free, regular_price, status, campus_id, attendees_count, banner_url) values (pg_temp.post(9), pg_temp.id('O'), 'Gig', 'Hall', now() + interval '3 days', false, 100, 'active', 'fulafia', 0, 'b');
insert into event_tickets (event_id, user_id, status, user_name, event_title, venue, event_date, banner_url, ticket_type, price_paid, ticket_code) values (pg_temp.post(9), pg_temp.id('Q'), 'valid', 'App b', 'Gig', 'Hall', now() + interval '3 days', 'b', 'regular', 100, 'APP201');
insert into payments (user_id, reference, amount, purpose, status) values (pg_temp.id('P'), 'app201', 500, 'boost', 'success');
set session_replication_role = origin;
select pg_temp.ok('the word is needed', pg_temp.try('P', 'select delete_my_account(''yes'')'), 'no: Type DELETE to confirm.');
select pg_temp.ok('staff can''t', left(pg_temp.try('S', 'select delete_my_account(''DELETE'')'), 30), 'no: You''re on the Plaza team. ');
select pg_temp.ok('suspended people write to us', left(pg_temp.try('N', 'select delete_my_account(''DELETE'')'), 30), 'no: Your account is suspended.');
select pg_temp.ok('not while people hold tickets', left(pg_temp.try('O', 'select delete_my_account(''DELETE'')'), 30), 'no: People have tickets for “G');
select pg_temp.ok('visitors can''t', pg_temp.try('', 'select delete_my_account(''DELETE'')'), 'refused');
select pg_temp.ok('P deletes their account', pg_temp.try('P', 'select delete_my_account('' delete '')'), '');
select pg_temp.ok('the account, sign-in and posts are gone', pg_temp.see(format('select (select count(*) from profiles where id = %1$L) + (select count(*) from auth.users where id = %1$L) + (select count(*) from marketplace_listings where seller_id = %1$L) + (select count(*) from roommate_requests where user_id = %1$L) + (select count(*) from notifications where user_id = %1$L) + (select count(*) from post_checks where owner_id = %1$L)', pg_temp.id('P'))), '0');
select pg_temp.ok('Q keeps the chat, without the voice note', pg_temp.see(format('select string_agg(content, '','' order by content collate "C") from messages where sender_id = %L', pg_temp.id('P'))), 'Removed,plain words');
select pg_temp.ok('payments stay on record', pg_temp.see('select count(*) from payments where reference = ''app201'''), '1');
select pg_temp.ok('the paper stays, without the name', pg_temp.see(format('select uploader_name from academic_materials where id = %L', pg_temp.post(8))), 'Former member');
select pg_temp.ok('their files are listed for removal, nobody else''s', pg_temp.see('select string_agg(bucket, '','' order by bucket) from files_to_remove'), 'avatars,cloudinary,verification-docs');
select pg_temp.ok('Q can''t write to someone who left', pg_temp.msg('Q', 1, 'hello?'), 'no: This person is no longer on Plaza.');
select pg_temp.ok('an old sign-in can''t write', pg_temp.msg('P', 1, 'boo'), 'refused');
select pg_temp.ok('or post', pg_temp.try('P', format('insert into marketplace_listings (seller_id, title, category, photos, price, status, campus_id) values (%L, ''Ghost'', ''other'', ''{https://api.plazapro.shop/storage/v1/object/public/marketplace-photos/a/1.jpg}'', 5, ''active'', ''fulafia'')', pg_temp.id('P'))), 'refused');
select pg_temp.ok('Q leaves too, and the chat goes', pg_temp.try('Q', 'select delete_my_account(''DELETE'')') || pg_temp.see(format('select count(*) from conversations where id = %L', pg_temp.post(1))), '0');
select pg_temp.ok('people can''t see the list of files or run the nightly job', pg_temp.try('R', 'select count(*) from files_to_remove') || pg_temp.try('R', 'select plaza_nightly()'), 'refusedrefused');
select pg_temp.ok('the nightly job runs', (plaza_nightly() ? 'files_waiting')::text, 'true');
