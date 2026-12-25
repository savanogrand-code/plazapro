-- Runs after app_201.sql. The live bits this file leans on:
create schema if not exists extensions; grant usage on schema extensions to public;
do $$ declare r record; begin
  for r in select * from (values ('listings','description text'),('listings','address text'),('listings','location text'),('listings','lodge_name text'),('listings','room_type text'),('listings','amenities text[]'),('listings','category text'),('marketplace_listings','description text'),('marketplace_listings','location_text text'),('marketplace_listings','category text'),
    ('campus_services','location text'),('campus_services','category text'),('listings','created_at timestamptz default now()'),('marketplace_listings','created_at timestamptz default now()')) v(t, c)
  loop execute format('alter table public.%I add column if not exists %s', r.t, r.c); end loop; end $$;
insert into storage.buckets (id, public) values ('chat-media', true) on conflict (id) do nothing;
do $$ begin create publication supabase_realtime; exception when duplicate_object then null; end $$;
\set ON_ERROR_STOP 1
begin;
\i stage2.sql
commit;
begin;
\i stage2.sql
commit;

create or replace function pg_temp.id(p text) returns uuid language sql as $$ select ('52000000-0000-0000-0000-00000000000' || case p when 'B' then 'a' when 'H' then 'b' when 'R' then 'c' when 'S' then 'd' else 'e' end)::uuid $$; -- B buyer, H seller and host, R stranger, S super admin, N no phone
create or replace function pg_temp.post(n int) returns uuid language sql as $$ select ('52000000-0000-0000-0000-0000000000f' || n)::uuid $$;
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got = want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
create or replace function pg_temp.see(q text) returns text language plpgsql volatile as $$ declare r text; begin execute q into r; return r; end $$;
create or replace function pg_temp.try(p text, q text) returns text language plpgsql as $$ declare n int; r text; begin
  perform set_config('request.jwt.claims', '{"aal":"aal2","role":"authenticated"}', false);
  perform set_config('request.jwt.claim.sub', case when p = '' then '' else pg_temp.id(p)::text end, false);
  if p = '' then set local role anon; else set local role authenticated; end if;
  if q ~* '^select' then execute q into r; else execute q; get diagnostics n = row_count; r := n; end if; reset role; perform set_config('request.jwt.claim.sub', '', false); perform set_config('request.jwt.claims', '', false); return coalesce(r, '');
  exception when others then reset role; perform set_config('request.jwt.claim.sub', '', false); perform set_config('request.jwt.claims', '', false); return case when sqlstate = '42501' then 'refused' else 'no: ' || sqlerrm end; end $$;

insert into auth.users (id, email) select pg_temp.id(p), 's2' || p || '@x.co' from unnest(array['B','H','R','S','N']) p;
set session_replication_role = replica;
insert into profiles (id, full_name) select pg_temp.id(p), '' from unnest(array['B','H','R','S','N']) p on conflict (id) do nothing;
update profiles set full_name = 'Stage ' || right(id::text, 1), campus_id = 'fulafia', phone_number = case when id = pg_temp.id('N') then null else '+234809000000' || (ascii(right(id::text, 1)) - 90) end, phone = null, is_suspended = false, is_verified = false, verification_status = 'unverified', is_admin = id = pg_temp.id('S'), role = case when id = pg_temp.id('S') then 'super_admin' else 'student' end where id::text like '52000000-%';
delete from marketplace_listings where campus_id = 'fulafia'; delete from listings where campus_id = 'fulafia';
insert into marketplace_listings (id, seller_id, title, category, description, location_text, price, status, campus_id, created_at) values
  (pg_temp.post(1), pg_temp.id('H'), 'Double door fridge', 'appliances', 'Cools very well', 'Close to Gandu Mosque, by the gate', 90000, 'active', 'fulafia', now()),
  (pg_temp.post(2), pg_temp.id('H'), 'Haier compact refrigerator', 'appliances', '', 'Gandu Mosque', 120000, 'active', 'fulafia', now() - interval '1 day'),
  (pg_temp.post(3), pg_temp.id('H'), 'Reading table', 'furniture', 'A chair comes with it', 'Maraba', 9000, 'active', 'fulafia', now()),
  (pg_temp.post(4), pg_temp.id('H'), 'Cable, 5 metres', 'other', '', 'Modern Market', 900, 'delisted', 'fulafia', now()),
  (pg_temp.post(5), pg_temp.id('H'), 'iPhone 11', 'electronics', '', 'Modern Market', 200000, 'active', 'fulafia', now());
insert into listings (id, owner_id, title, category, description, address, rent_amount, status, campus_id) values (pg_temp.post(6), pg_temp.id('H'), 'Sunrise Lodge', 'self_contained', 'Borehole water', 'Behind stadium, Bukan Sidi', 200000, 'active', 'fulafia');
insert into conversations (id, participant_1, participant_2, listing_id, listing_type) values (pg_temp.post(7), pg_temp.id('B'), pg_temp.id('H'), pg_temp.post(1)::text, 'marketplace'), (pg_temp.post(8), pg_temp.id('B'), pg_temp.id('N'), pg_temp.post(1)::text, 'marketplace');
set session_replication_role = origin;

create or replace function pg_temp.found(w text, a text default '') returns text language sql volatile as $$ select coalesce(string_agg(right(x.id::text, 1), ','), '-') from market_search('fulafia', w, a) x $$;
select pg_temp.ok('a misspelt word finds a fridge', pg_temp.found('frige'), '2,1');
select pg_temp.ok('fridge finds both names for it, the title that says it first', pg_temp.found('I need a Fridge'), '1,2');
select pg_temp.ok('swapped letters', pg_temp.found('frigde') || pg_temp.found('chiar'), '13');
select pg_temp.ok('words in the description count', pg_temp.found('chair'), '3');
select pg_temp.ok('and the area', pg_temp.found('fridge gandu'), '1,2');
select pg_temp.ok('plurals', pg_temp.found('phones') || pg_temp.found('tables'), '53');
select pg_temp.ok('table doesn''t find a cable, and closed posts stay hidden', pg_temp.found('table') || pg_temp.found('cable'), '3-');
select pg_temp.ok('nonsense finds nothing', pg_temp.found('zzzz'), '-');
select pg_temp.ok('no words: everything', pg_temp.see('select count(*) from market_search(''fulafia'', '''', '''')'), '4');
select pg_temp.ok('area only', pg_temp.found('', 'maraba') || pg_temp.found('', 'modren market'), '35');
select pg_temp.ok('odd characters are just words', pg_temp.found('%_''"();--'), pg_temp.found(''));
select pg_temp.ok('another campus sees none of it', pg_temp.see('select count(*) from market_search(''ui'', ''fridge'')'), '0');
select pg_temp.ok('lodges by name, area and amenity words', pg_temp.see('select count(*) from housing_search(''fulafia'', ''sunrize'')') || pg_temp.see('select count(*) from housing_search(''fulafia'', ''bukan sidi'')') || pg_temp.see('select count(*) from housing_search(''fulafia'', ''borehole'')') || pg_temp.see('select count(*) from housing_search(''fulafia'', ''selfcon'')'), '1111');
select pg_temp.ok('areas to tap', pg_temp.see('select string_agg(a, ''|'') from search_areas(''fulafia'', ''market'') a'), 'Gandu Mosque|Maraba|Modern Market');
select pg_temp.ok('visitors can search', (pg_temp.try('', 'select count(*) from market_search(''fulafia'', ''fridge'')') ~ '^\d+$')::text, 'true');

-- Offers
create or replace function pg_temp.offer(p text, n text, c int default 7) returns text language sql volatile as $$ select left(regexp_replace(pg_temp.try(p, format('select make_offer(%L, %s)', pg_temp.post(c), n)), '^[0-9a-f-]{36}$', 'sent'), 42) $$;
create or replace function pg_temp.last() returns uuid language sql volatile as $$ select id from offers where conversation_id = pg_temp.post(7) order by created_at desc, (status = 'pending') desc limit 1 $$;
create or replace function pg_temp.states() returns text language sql volatile as $$ select string_agg(amount::int || ' ' || status, ', ' order by amount) from offers where conversation_id = pg_temp.post(7) $$;
select pg_temp.ok('an offer', pg_temp.offer('B', '80000'), 'sent');
select pg_temp.ok('its message is in the chat', pg_temp.see(format('select m.content from offers o join messages m on m.id = o.message_id where o.id = %L', pg_temp.last())), '[OFFER:80000]');
select pg_temp.ok('silly amounts', pg_temp.offer('B', '0') || pg_temp.offer('B', '-5') || pg_temp.offer('B', '1000000001') || pg_temp.offer('B', 'null'), repeat('no: Enter a valid amount.', 4));
select pg_temp.ok('not on your own post', pg_temp.offer('H', '80000'), left('no: This is your own post. Only the other person can', 42));
select pg_temp.ok('not by a stranger or a visitor', pg_temp.offer('R', '80000') || pg_temp.offer('', '80000'), 'refusedrefused');
select pg_temp.ok('not to someone who doesn''t own it', pg_temp.offer('B', '80000', 8), 'refused');
select pg_temp.ok('a new offer replaces the waiting one', pg_temp.offer('B', '85000') || ' ' || pg_temp.states(), 'sent 80000 cancelled, 85000 pending');
select pg_temp.ok('the buyer can''t accept their own offer', pg_temp.try('B', format('select answer_offer(%L, true)', pg_temp.last())), 'refused');
select pg_temp.ok('nor write to the table', pg_temp.try('B', format('update offers set status = ''accepted'' where id = %L', pg_temp.last())) || pg_temp.try('B', format('insert into offers (conversation_id, listing_id, buyer_id, seller_id, amount) values (%L, %L, %L, %L, 1)', pg_temp.post(7), pg_temp.post(1), pg_temp.id('B'), pg_temp.id('H'))), 'refusedrefused');
select pg_temp.ok('both see it, a stranger and visitors don''t', pg_temp.try('B', 'select count(*) from offers') || pg_temp.try('H', 'select count(*) from offers') || pg_temp.try('R', 'select count(*) from offers') || pg_temp.try('', 'select count(*) from offers'), '220refused');
select pg_temp.ok('the seller says no', pg_temp.try('H', format('select answer_offer(%L, false)', pg_temp.last())) || pg_temp.states(), '80000 cancelled, 85000 declined');
select pg_temp.ok('only once', left(pg_temp.try('H', format('select answer_offer(%L, true)', pg_temp.last())), 35), left('no: This offer has already been answered', 35));
select pg_temp.ok('taking one back', pg_temp.offer('B', '86000') || pg_temp.try('H', format('select withdraw_offer(%L)', pg_temp.last())) || pg_temp.try('B', format('select withdraw_offer(%L)', pg_temp.last())) || ' ' || pg_temp.states(), 'sentno: This offer has already been answered or changed. 80000 cancelled, 85000 declined, 86000 cancelled');
select pg_temp.offer('B', '88000');
update marketplace_listings set status = 'delisted' where id = pg_temp.post(1);
select pg_temp.ok('a closed post can''t be sold', left(pg_temp.try('H', format('select answer_offer(%L, true)', pg_temp.last())), 28), left('no: You''ve closed this post, so', 28));
select pg_temp.ok('or get offers', pg_temp.offer('B', '5'), left('no: This isn''t open to offers any more.', 42));
update marketplace_listings set status = 'active' where id = pg_temp.post(1);
select pg_temp.ok('the seller says yes', pg_temp.try('H', format('select answer_offer(%L, true)', pg_temp.last())) || pg_temp.see(format('select content from messages where conversation_id = %L and sender_id = %L order by content limit 1', pg_temp.post(7), pg_temp.id('H'))), 'I accept your offer of ₦88,000. Let''s agree a place to meet.');
select pg_temp.ok('no second offer after a yes', left(pg_temp.offer('B', '5'), 30), left('no: Your offer was already accepted', 30));

-- Numbers
select pg_temp.ok('opening a chat doesn''t show a number', pg_temp.try('B', format('select get_contact_phone(%L)', pg_temp.id('H'))) || pg_temp.try('B', format('select chat_numbers(%L)', pg_temp.post(7))), '{"mine": false, "theirs": null}');
select pg_temp.ok('H shares theirs', pg_temp.try('H', format('select share_number(%L, true)', pg_temp.post(7))) || pg_temp.try('B', format('select chat_numbers(%L)', pg_temp.post(7))), '{"mine": false, "theirs": "+2348090000008"}');
select pg_temp.ok('only theirs', pg_temp.try('H', format('select chat_numbers(%L)', pg_temp.post(7))) || pg_temp.try('H', format('select get_contact_phone(%L)', pg_temp.id('B'))), '{"mine": true, "theirs": null}');
select pg_temp.ok('nobody else gets it', pg_temp.try('R', format('select get_contact_phone(%L)', pg_temp.id('H'))) || pg_temp.try('R', format('select chat_numbers(%L)', pg_temp.post(7))) || pg_temp.try('R', format('select share_number(%L, true)', pg_temp.post(7))) || pg_temp.try('R', 'select count(*) from phone_shares'), 'refusedrefused');
select pg_temp.ok('sharing twice says it once', pg_temp.try('H', format('select share_number(%L, true)', pg_temp.post(7))) || pg_temp.see(format('select count(*) from messages where conversation_id = %L and content like ''I shared my phone%%''', pg_temp.post(7))), '1');
select pg_temp.ok('a block hides it', pg_temp.try('H', format('select block_person(%L, true)', pg_temp.id('B'))) || pg_temp.try('B', format('select chat_numbers(%L)', pg_temp.post(7))) || pg_temp.offer('B', '5'), '{"mine": false, "theirs": null}' || pg_temp.offer('B', '5'));
select pg_temp.ok('and offers', (pg_temp.offer('B', '5') like 'no:%')::text, 'true');
select pg_temp.try('H', format('select block_person(%L, false)', pg_temp.id('B')));
select pg_temp.ok('taking it back', pg_temp.try('H', format('select share_number(%L, false)', pg_temp.post(7))) || pg_temp.try('B', format('select get_contact_phone(%L)', pg_temp.id('H'))), '');
select pg_temp.ok('no number to share', pg_temp.try('N', format('select share_number(%L, true)', pg_temp.post(8))), 'no: Add your phone number to your profile first.');
select pg_temp.ok('chat files stay private and small', pg_temp.see('select public || '' '' || file_size_limit from storage.buckets where id = ''chat-media'''), 'false 10485760');

-- Student to host
insert into storage.objects (bucket_id, name) select 'verification-docs', pg_temp.id('B') || '/' || f from unnest(array['id.jpg','selfie.jpg','nin.jpg','deed.jpg','nin2.jpg','deed2.jpg','selfie2.jpg']) f;
create or replace function pg_temp.apply(cols text) returns text language sql volatile as $$ select pg_temp.try('B', 'insert into user_kyc (user_id, ' || (select string_agg(split_part(c, '=', 1), ',') from unnest(string_to_array(cols, ',')) c) || ') values (' || quote_literal(pg_temp.id('B')) || ',' || (select string_agg(quote_literal(case when c like 'matric%' then split_part(c, '=', 2) else pg_temp.id('B') || '/' || split_part(c, '=', 2) end), ',') from unnest(string_to_array(cols, ',')) c) || ') on conflict (user_id) do update set ' || (select string_agg(split_part(c, '=', 1) || ' = excluded.' || split_part(c, '=', 1), ',') from unnest(string_to_array(cols, ',')) c)) $$;
create or replace function pg_temp.kyc() returns text language sql volatile as $$ select concat_ws(' ', k.status, k.kind, k.verified_as, p.verification_status, p.is_verified::text) from user_kyc k join profiles p on p.id = k.user_id where k.user_id = pg_temp.id('B') $$;
create or replace function pg_temp.decide(ok boolean, why text default null) returns text language sql volatile as $$ select pg_temp.try('S', format('select console_decide_id(%L, %L, %L)', pg_temp.id('B'), ok, why)) $$;
select pg_temp.ok('a student is verified', pg_temp.apply('student_id_url=id.jpg,selfie_with_id_url=selfie.jpg,matric_number=FUL/1') || pg_temp.decide(true) || pg_temp.kyc(), '1verified student verified true');
select pg_temp.ok('and can''t send the same thing again', pg_temp.apply('student_id_url=id.jpg,selfie_with_id_url=selfie2.jpg,matric_number=FUL/1'), 'no: You''re already verified.');
select pg_temp.ok('but can apply as a host, badge kept', pg_temp.apply('nin_url=nin.jpg,property_doc_url=deed.jpg,selfie_with_id_url=selfie2.jpg') || pg_temp.kyc(), '1pending host student verified true');
select pg_temp.ok('the app''s own "pending" doesn''t take the badge', pg_temp.try('B', format('update profiles set verification_status = ''pending'' where id = %L', pg_temp.id('B'))) || pg_temp.kyc(), '1pending host student verified true');
select pg_temp.ok('not a host yet', is_verified_host(pg_temp.id('B'))::text, 'false');
select pg_temp.ok('admins see what it is', (pg_temp.try('S', format('select admin_kyc_review(%L)', pg_temp.id('B'))) like '%Already verified as a student, now applying as a host%')::text, 'true');
select pg_temp.ok('and it waits in the queue', pg_temp.see(format('select count(*) from user_kyc where status = ''pending'' and user_id = %L', pg_temp.id('B'))), '1');
select pg_temp.ok('no second try while waiting', left(pg_temp.apply('nin_url=nin2.jpg,property_doc_url=deed2.jpg'), 30), left('no: Your documents are already being', 30));
select pg_temp.ok('refused: still a verified student', pg_temp.decide(false, 'The deed is too blurry to read.') || pg_temp.kyc() || pg_temp.see(format('select count(*) from user_achievements where user_id = %L', pg_temp.id('B'))), 'verified student verified true1');
select pg_temp.ok('and told so', (pg_temp.see(format('select string_agg(title || body, '' '') from notifications where user_id = %L', pg_temp.id('B'))) like '%host application needs another look%blurry%still verified%')::text, 'true');
select pg_temp.ok('nobody can set the badge columns themselves', pg_temp.try('B', format('update user_kyc set verified_as = ''host'', kind = ''host'' where user_id = %L', pg_temp.id('B'))), 'no: You''re already verified.');
select pg_temp.ok('a second try is approved', pg_temp.apply('nin_url=nin2.jpg,property_doc_url=deed2.jpg,selfie_with_id_url=selfie2.jpg') || pg_temp.decide(true) || pg_temp.kyc() || pg_temp.see(format('select is_verified_host(%L)::text', pg_temp.id('B'))), '1verified host verified truetrue');
select pg_temp.ok('a host can''t apply again', pg_temp.apply('nin_url=nin.jpg,property_doc_url=deed.jpg'), 'no: You''re already verified.');
select pg_temp.ok('taking the badge away still works', pg_temp.decide(false, 'The deed was forged, sorry.') || pg_temp.kyc(), 'rejected host rejected false');

-- Events
set session_replication_role = replica;
insert into campus_events (id, organizer_id, title, status, campus_id, event_date, is_free, banner_url, regular_price) values (pg_temp.post(1), pg_temp.id('H'), 'Old', 'active', 'fulafia', now() - interval '2 days', false, 'b', 1000), (pg_temp.post(2), pg_temp.id('H'), 'Tonight', 'active', 'fulafia', now() - interval '3 hours', true, 'b', 0), (pg_temp.post(3), pg_temp.id('H'), 'Taken down', 'rejected', 'fulafia', now() - interval '3 days', true, 'b', 0);
insert into ticket_sales (ticket_id, event_id, organizer_id, event_title, campus_id, gross, percent, plaza_share, organizer_share) values (gen_random_uuid(), pg_temp.post(1), pg_temp.id('H'), 'Old', 'fulafia', 1000, 5, 50, 950);
insert into payout_accounts (user_id, bank, account_number, account_name) values (pg_temp.id('H'), 'Bank', '0123456789', 'Stage H') on conflict do nothing;
set session_replication_role = origin;
select pg_temp.ok('nobody ends one by hand', pg_temp.try('H', format('update campus_events set status = ''past'' where id = %L', pg_temp.post(2))) || pg_temp.see(format('select status from campus_events where id = %L', pg_temp.post(2))), '1active');
select pg_temp.ok('the nightly job closes what is over, nothing else', (plaza_nightly() ? 'files_waiting')::text || pg_temp.see('select string_agg(status, '','' order by title) from campus_events where id::text like ''52000000-%'''), 'truepast,rejected,active');
select pg_temp.ok('the organizer can still be paid', (select state || owed from event_money(pg_temp.post(1))), 'ready950');
select pg_temp.ok('a finished event can''t be used again', pg_temp.try('H', format('update campus_events set event_date = now() + interval ''9 days'' where id = %L', pg_temp.post(1))) || pg_temp.try('H', format('update campus_events set status = ''active'' where id = %L', pg_temp.post(1))), repeat('no: This event is over. Post a new one.', 2));
select pg_temp.ok('and says nothing when only words change', pg_temp.try('H', format('update campus_events set description = ''Thanks all'' where id = %L', pg_temp.post(1))), '1');
