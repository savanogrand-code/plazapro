-- Runs after chats.sql
\set ON_ERROR_STOP 1
begin;
\i come_back.sql
commit;
begin;
\i come_back.sql
commit;
create or replace function pg_temp.id(n int) returns uuid language sql as $$ select ('55000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid $$; -- 1 asks, 2 and 3 sell, 4 blocked by 1, 5 suspended, 6 other campus, 9 admin
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got is not distinct from want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ', want ' || coalesce(want, 'null') || ')' end $$;
create or replace function pg_temp.try(n int, q text) returns text language plpgsql as $$ declare r text; begin
  perform set_config('request.jwt.claims', '{"aal":"aal2","role":"authenticated"}', false);
  perform set_config('request.jwt.claim.sub', case when n = 0 then '' else pg_temp.id(n)::text end, false);
  if n = 0 then set local role anon; else set local role authenticated; end if;
  execute q into r; reset role; perform set_config('request.jwt.claim.sub', '', false); return r;
  exception when others then reset role; perform set_config('request.jwt.claim.sub', '', false); return case when sqlstate = '42501' then 'refused' else 'no: ' || sqlerrm end; end $$;
create or replace function pg_temp.at(n int, t text) returns text language sql as $$ select pg_temp.try(n, replace(t, '#', '55000000-0000-0000-0000-0000000000')) $$; -- #20 is id(20)
insert into auth.users (id, email) select pg_temp.id(n), 'cb' || n || '@x.co' from generate_series(1, 9) n;
set session_replication_role = replica;
insert into profiles (id, full_name) select pg_temp.id(n), 'P' || n from generate_series(1, 9) n on conflict (id) do nothing;
update profiles set full_name = 'P' || right(id::text, 1)::int, campus_id = 'fulafia', is_suspended = false, notifications_enabled = true where id between pg_temp.id(1) and pg_temp.id(9);
update profiles set is_suspended = true where id = pg_temp.id(5);
update profiles set campus_id = 'ui' where id = pg_temp.id(6);
update profiles set is_admin = true, role = 'super_admin' where id = pg_temp.id(9);
delete from marketplace_listings where campus_id = 'fulafia'; delete from listings where campus_id = 'fulafia'; delete from section_people;
update sections set status = 'on', who_see = 'everyone', who_post = 'everyone', daily_limit = null where campus_id = 'fulafia' and section in ('market', 'housing');
update sections set status = 'soon' where campus_id = 'fulafia' and section = 'services';
insert into marketplace_listings (id, seller_id, title, category, description, location_text, price, status, campus_id) values
  (pg_temp.id(20), pg_temp.id(2), 'Haier fridge', 'appliances', '', 'Gandu', 45000, 'active', 'fulafia'), (pg_temp.id(21), pg_temp.id(2), 'Sold fan', 'appliances', '', 'Gandu', 5000, 'sold', 'fulafia'),
  (pg_temp.id(22), pg_temp.id(3), 'Small fridge', 'appliances', '', 'Maraba', 30000, 'active', 'fulafia'), (pg_temp.id(23), pg_temp.id(4), 'Fridge too', 'appliances', '', 'Maraba', 30000, 'active', 'fulafia');
insert into blocked_users (blocker_id, blocked_id) values (pg_temp.id(1), pg_temp.id(4));
set session_replication_role = origin;

-- Asking
select pg_temp.ok('visitors can''t ask', pg_temp.try(0, 'select post_wanted(''market'', ''A fridge'')'), 'refused');
select pg_temp.ok('nor write to the table', pg_temp.try(1, 'insert into wanted_posts (user_id, campus_id, section, what) values (auth.uid(), ''fulafia'', ''market'', ''Hello'') returning id'), 'refused');
select pg_temp.ok('nor read it straight', pg_temp.try(1, 'select count(*) from wanted_posts') || pg_temp.try(0, 'select count(*) from wanted_answers'), 'refusedrefused');
select pg_temp.ok('someone asks', (pg_temp.try(1, 'select post_wanted(''market'', ''  Small   fridge '', ''Gandu'', 50000, ''Must be cold'')') ~ '^[0-9a-f-]{36}$')::text, 'true');
update wanted_posts set id = pg_temp.id(50) where user_id = pg_temp.id(1);
select pg_temp.ok('tidied up, in their own campus, for 30 days', (select concat_ws('|', what, location, max_price, description, campus_id, status, expires_at::date - created_at::date) from wanted_posts where id = pg_temp.id(50)), 'Small fridge|Gandu|50000|Must be cold|fulafia|active|30');
select pg_temp.ok('too short', pg_temp.try(1, 'select post_wanted(''market'', '' a '')'), 'no: Say what you need in 3 to 80 letters.');
select pg_temp.ok('odd section', pg_temp.try(1, 'select post_wanted(''food'', ''Jollof'')') || pg_temp.try(1, 'select post_wanted(null, ''Jollof'')'), repeat('no: Choose what you''re looking for.', 2));
select pg_temp.ok('odd price', pg_temp.try(1, 'select post_wanted(''market'', ''Fan'', null, 0)'), 'no: Check the price.');
select pg_temp.ok('a section that isn''t open', pg_temp.try(1, 'select post_wanted(''services'', ''A barber'')'), 'no: Services isn''t open on your campus right now.');
select pg_temp.ok('suspended people can''t ask', pg_temp.try(5, 'select post_wanted(''market'', ''Fan'')'), 'no: Your account is suspended, so you can''t post.');
insert into section_people (user_id, section, access) values (pg_temp.id(3), 'market', 'block');
select pg_temp.ok('nor someone the team blocked in this section', pg_temp.try(3, 'select post_wanted(''market'', ''Fan'')'), 'no: You can''t post here. Contact support if you think that''s wrong.');
delete from section_people;
select pg_temp.ok('three at a time', (pg_temp.try(1, 'select post_wanted(''housing'', ''Self contain'')') ~ '^[0-9a-f-]{36}$')::text || (pg_temp.try(1, 'select post_wanted(''market'', ''Standing fan'')') ~ '^[0-9a-f-]{36}$')::text || pg_temp.try(1, 'select post_wanted(''market'', ''Bed'')'), 'truetrueno: You can ask for 3 things at a time. Close one first.');

-- Reading
select pg_temp.ok('everyone sees them, visitors too', pg_temp.try(0, 'select count(*) from wanted(''fulafia'')') || pg_temp.try(2, 'select count(*) from wanted(''fulafia'', ''market'')'), '32');
select pg_temp.ok('and can search, small mistakes included', pg_temp.try(0, 'select string_agg(x ->> ''what'', '','') from wanted(''fulafia'', null, ''frige'') x'), 'Small fridge');
select pg_temp.ok('page by page', pg_temp.try(0, 'select count(*) from wanted(''fulafia'', null, '''', 2, 2)'), '1');
select pg_temp.ok('nothing private comes along', pg_temp.at(0, 'select string_agg(k, '','' order by k) from jsonb_object_keys(wanted_one(''#50'')) k'), 'answered,answers,area,campus_id,chat,created_at,expires_at,id,max_price,name,note,photo,section,state,user_id,verified,what');
select pg_temp.ok('not another campus', pg_temp.try(0, 'select count(*) from wanted(''ui'')'), '0');
select pg_temp.ok('nor someone with a block between them', pg_temp.try(4, 'select count(*) from wanted(''fulafia'')') || coalesce(pg_temp.at(4, 'select wanted_one(''#50'')'), '-'), '0-');
update sections set status = 'off' where campus_id = 'fulafia' and section = 'market';
select pg_temp.ok('nor when the section closes', pg_temp.try(2, 'select count(*) from wanted(''fulafia'')') || coalesce(pg_temp.at(2, 'select wanted_one(''#50'')'), '-'), '1-');
update sections set status = 'on' where campus_id = 'fulafia' and section = 'market';
select pg_temp.ok('the inside functions stay inside', pg_temp.at(1, 'select wanted_json(null)') || pg_temp.at(0, 'select wanted_open(null)'), 'refusedrefused');

-- "I have this"
select pg_temp.ok('visitors can''t answer', pg_temp.at(0, 'select answer_wanted(''#50'', ''#20'')'), 'refused');
select pg_temp.ok('only with your own post', pg_temp.at(2, 'select answer_wanted(''#50'', ''#22'')'), 'no: Choose one of your own posts that is up now.');
select pg_temp.ok('that is still up', pg_temp.at(2, 'select answer_wanted(''#50'', ''#21'')'), 'no: Choose one of your own posts that is up now.');
select pg_temp.ok('not your own', pg_temp.at(1, 'select answer_wanted(''#50'', ''#20'')'), 'no: This is your own post.');
select pg_temp.ok('not when blocked', pg_temp.at(4, 'select answer_wanted(''#50'', ''#23'')'), 'no: You can''t contact this person.');
select pg_temp.ok('not a made-up one', pg_temp.at(2, 'select answer_wanted(''#77'', ''#20'')'), 'no: This is no longer on Plaza.');
create temp table said as select pg_temp.at(2, 'select answer_wanted(''#50'', ''#20'')') x;
select pg_temp.ok('a seller answers', ((select x from said) = (select id::text from conversations where pg_temp.id(1) in (participant_1, participant_2) and pg_temp.id(2) in (participant_1, participant_2)))::text, 'true');
select pg_temp.ok('the chat is about that post', (select listing_type || (listing_id = pg_temp.id(20)::text) from conversations where participant_1 = pg_temp.id(1) and participant_2 = pg_temp.id(2)), 'marketplacetrue');
select pg_temp.ok('and says so, from the seller', (select string_agg(m.content || (m.sender_id = pg_temp.id(2)), '') from messages m join conversations c on c.id = m.conversation_id where c.participant_2 = pg_temp.id(2)), 'You asked for “Small fridge”. I have this: Haier fridge, ₦45,000.true');
select pg_temp.ok('answering twice sends it once', (pg_temp.at(2, 'select answer_wanted(''#50'', ''#20'')') is not null)::text || (select count(*) from messages where sender_id = pg_temp.id(2)), 'true1');
select pg_temp.ok('the asker sees how many, the seller that they did', pg_temp.at(1, 'select wanted_one(''#50'') ->> ''answers''') || pg_temp.at(2, 'select wanted_one(''#50'') ->> ''answered''') || pg_temp.at(3, 'select wanted_one(''#50'') ->> ''answered'''), '1truefalse');
select pg_temp.ok('with the way to that chat, for the two of them only', (pg_temp.at(2, 'select wanted_one(''#50'') ->> ''chat''') = (select id::text from conversations where participant_1 = pg_temp.id(1) and participant_2 = pg_temp.id(2)))::text || coalesce(pg_temp.at(3, 'select wanted_one(''#50'') ->> ''chat'''), '-') || coalesce(pg_temp.at(0, 'select wanted_one(''#50'') ->> ''chat'''), '-'), 'true--');
insert into conversations (id, participant_1, participant_2, listing_id, listing_type) values (pg_temp.id(60), pg_temp.id(3), pg_temp.id(1), 'old', 'housing');
select pg_temp.ok('a chat they already have is used', pg_temp.at(3, 'select answer_wanted(''#50'', ''#22'')'), pg_temp.id(60)::text);

-- Closing, reports, the team
select pg_temp.at(2, 'select close_wanted(''#50'')') \g /dev/null
select pg_temp.ok('others can''t close it', (select status from wanted_posts where id = pg_temp.id(50)), 'active');
select pg_temp.at(2, 'select send_report(''wanted'', ''#50'', ''rude'')') \g /dev/null
select pg_temp.ok('it can be reported', (select title || status from reports where target_id = pg_temp.id(50)), 'Wanted: Small fridgepending');
select pg_temp.ok('the team sees it', pg_temp.at(9, 'select console_posts(p_kind => ''wanted'', p_state => ''live'', p_q => ''fridge'') -> 0 ->> ''title''') || pg_temp.at(9, 'select console_post(''wanted'', ''#50'') ->> ''about'''), 'Small fridgeMust be cold');
select pg_temp.ok('other people don''t', pg_temp.at(1, 'select console_post(''wanted'', ''#50'')'), 'refused');
select pg_temp.at(9, 'select decide_report(''wanted'', ''#50'', ''take_down'', ''Rude words'')') \g /dev/null
select pg_temp.ok('and takes it down', (select status from wanted_posts where id = pg_temp.id(50)) || pg_temp.try(2, 'select count(*) from wanted(''fulafia'', ''market'')'), 'rejected1');
select pg_temp.ok('the owner sees that', pg_temp.at(1, 'select wanted_one(''#50'') ->> ''state'''), 'down');
select pg_temp.at(9, 'select console_act(''[{"kind":"wanted","id":"#50"}]'', ''restore'')') \g /dev/null
select pg_temp.ok('the team can put it back', (select status from wanted_posts where id = pg_temp.id(50)), 'active');
select pg_temp.at(9, 'select console_act(''[{"kind":"wanted","id":"#50"}]'', ''take_down'', ''No'')') \g /dev/null
select pg_temp.ok('and down again', (select status from wanted_posts where id = pg_temp.id(50)), 'rejected');
select pg_temp.ok('the owner closes one', coalesce(pg_temp.try(1, 'select close_wanted((select (x ->> ''id'')::uuid from my_wanted() x where x ->> ''what'' = ''Standing fan''))'), '') || pg_temp.try(1, 'select string_agg((x ->> ''what'') || '':'' || (x ->> ''state''), '','' order by x ->> ''what'') from my_wanted() x'), 'Self contain:live,Small fridge:down,Standing fan:closed');
update wanted_posts set expires_at = now() - interval '1 minute' where what = 'Self contain';
select pg_temp.ok('gone after 30 days, before the nightly job even runs', pg_temp.try(2, 'select count(*) from wanted(''fulafia'')') || (select state from console.posts where kind = 'wanted' and title = 'Self contain'), '0closed');
select plaza_nightly() \g /dev/null
select pg_temp.ok('which closes it', (select status from wanted_posts where what = 'Self contain'), 'closed');
select pg_temp.ok('the post of someone suspended later disappears', (pg_temp.try(1, 'select post_wanted(''market'', ''Kettle'')') is not null)::text || pg_temp.try(2, 'select count(*) from wanted(''fulafia'')'), 'true1');
update profiles set is_suspended = true where id = pg_temp.id(1);
select pg_temp.ok('(suspended)', pg_temp.try(2, 'select count(*) from wanted(''fulafia'')'), '0');
update profiles set is_suspended = false where id = pg_temp.id(1);

-- Saved searches
update campuses set is_active = true where id = 'ui';
select pg_temp.ok('visitors can''t save', pg_temp.try(0, 'select save_search(''fulafia'', ''market'', ''fan'')'), 'refused');
select pg_temp.ok('an empty search', pg_temp.try(1, 'select save_search(''fulafia'', ''market'', '' the '')'), 'no: Search for something first.');
select pg_temp.ok('saving twice is one', (pg_temp.try(1, 'select save_search(''fulafia'', ''market'', ''Fan '', '''', null, null, null, 10000)') = pg_temp.try(1, 'select save_search(''fulafia'', ''market'', ''fan'', '''', null, null, null, 10000)'))::text, 'true');
select pg_temp.ok('only yours', pg_temp.try(1, 'select count(*) from saved_searches') || pg_temp.try(2, 'select count(*) from saved_searches') || pg_temp.try(0, 'select count(*) from saved_searches'), '10refused');
select pg_temp.ok('no writing around the function', pg_temp.try(1, 'insert into saved_searches (user_id, campus_id, section, words) values (auth.uid(), ''fulafia'', ''market'', ''x'') returning id') || pg_temp.try(1, 'update saved_searches set alerted_at = null returning id'), 'refusedrefused');
do $$ begin perform pg_temp.try(1, format('select save_search(''fulafia'', ''market'', ''thing%s'')', n)) from generate_series(1, 9) n; end $$;
select pg_temp.ok('ten at most', pg_temp.try(1, 'select save_search(''fulafia'', ''market'', ''one more'')'), 'no: You can keep 10 alerts. Remove one first.');
select pg_temp.ok('removing one makes room', (pg_temp.try(1, 'delete from saved_searches where words = ''thing9'' returning ''gone''')) || (pg_temp.try(1, 'select save_search(''fulafia'', ''housing'', ''water'', ''gandu'')') is not null)::text, 'gonetrue');
select pg_temp.try(2, 'select save_search(''fulafia'', ''market'', ''fan'')') is null, pg_temp.try(4, 'select save_search(''fulafia'', ''market'', ''fan'')') is null, pg_temp.try(5, 'select save_search(''fulafia'', ''market'', ''fan'')') is null \g /dev/null

delete from notifications;
create or replace function pg_temp.told() returns text language sql as $$ select coalesce(string_agg(right(user_id::text, 1) || ':' || title || '|' || body || '|' || (data ->> 'route'), ' ; ' order by user_id, title), '-') from notifications where type = 'search' $$;
insert into marketplace_listings (id, seller_id, title, category, description, location_text, price, status, campus_id) values (pg_temp.id(30), pg_temp.id(2), 'Standing fan', 'appliances', '', 'Gandu', 9000, 'active', 'fulafia');
select pg_temp.ok('one alert, to the person who asked. Not the seller, a suspended person, or …', (select string_agg(right(user_id::text, 1), ',' order by user_id) from notifications where type = 'search'), '1,4');
select pg_temp.ok('it says what and opens the post', (select title || '|' || body || '|' || (data ->> 'route') from notifications where type = 'search' and user_id = pg_temp.id(1)), 'Just posted: Standing fan|₦9,000. Gandu|/market/' || pg_temp.id(30));
insert into marketplace_listings (id, seller_id, title, category, location_text, price, status, campus_id) values (pg_temp.id(31), pg_temp.id(4), 'Table fan', 'appliances', 'Gandu', 8000, 'active', 'fulafia');
select pg_temp.ok('someone they blocked: nothing, and nothing is counted', (select count(*)::text from notifications where type = 'search' and user_id = pg_temp.id(1)) || (select fresh from saved_searches where user_id = pg_temp.id(1) and words = 'fan'), '11');
insert into marketplace_listings (id, seller_id, title, category, location_text, price, status, campus_id) values (pg_temp.id(32), pg_temp.id(2), 'Old fan', 'appliances', 'Gandu', 8000, 'active', 'fulafia'), (pg_temp.id(33), pg_temp.id(2), 'Dear fan', 'appliances', 'Gandu', 80000, 'active', 'fulafia'),
  (pg_temp.id(34), pg_temp.id(2), 'Hidden fan', 'appliances', 'Gandu', 800, 'pending_approval', 'fulafia'), (pg_temp.id(35), pg_temp.id(2), 'Fan elsewhere', 'appliances', 'Gandu', 800, 'active', 'ui');
select pg_temp.ok('a second the same day is only counted; too dear, hidden or on another campus isn''t', (select count(*)::text from notifications where type = 'search' and user_id = pg_temp.id(1)) || (select fresh from saved_searches where user_id = pg_temp.id(1) and words = 'fan'), '12');
update marketplace_listings set status = 'sold' where id = pg_temp.id(32); update marketplace_listings set status = 'active' where id = pg_temp.id(32);
select pg_temp.ok('down and up again isn''t new', (select fresh::text from saved_searches where user_id = pg_temp.id(1) and words = 'fan'), '2');
update saved_searches set alerted_at = now() - interval '25 hours';
update marketplace_listings set status = 'active' where id = pg_temp.id(34);
select pg_temp.ok('the next day it sums up, and an approved post counts then', (select title || '|' || body || '|' || (data ->> 'route' = '/alerts/' || (select id from saved_searches where user_id = pg_temp.id(1) and words = 'fan')) from notifications where type = 'search' and user_id = pg_temp.id(1) order by id = id, created_at desc limit 1), '3 new posts match your alert|The latest is Hidden fan. ₦800. Gandu|true');
select pg_temp.ok('looking resets the count', pg_temp.try(1, 'update saved_searches set fresh = 0 where words = ''fan'' returning fresh') || coalesce(pg_temp.try(2, 'update saved_searches set fresh = 5 where user_id <> auth.uid() returning fresh'), '-'), '0-');
insert into listings (id, owner_id, title, category, description, address, rent_amount, status, campus_id, amenities) values (pg_temp.id(40), pg_temp.id(2), 'Blue lodge', 'self_contained', '', 'Gandu', 90000, 'active', 'fulafia', '{water}');
select pg_temp.ok('lodges, by area and amenity', (select title || '|' || (data ->> 'route') from notifications where type = 'search' and title like '%Blue%'), 'Just posted: Blue lodge|/housing/' || pg_temp.id(40));
update sections set who_see = 'students' where campus_id = 'fulafia' and section = 'market'; update profiles set role = 'landlord' where id = pg_temp.id(1); update saved_searches set alerted_at = null; delete from notifications;
insert into marketplace_listings (seller_id, title, category, price, status, campus_id) values (pg_temp.id(3), 'White fan', 'appliances', 100, 'active', 'fulafia');
select pg_temp.ok('nobody hears about a section they can''t see', (select count(*)::text from notifications where type = 'search' and user_id = pg_temp.id(1)), '0');
update sections set who_see = 'everyone' where campus_id = 'fulafia' and section = 'market';

-- A broken alert never stops a post
alter table saved_searches rename to saved_searches_x;
\set VERBOSITY terse
insert into marketplace_listings (id, seller_id, title, category, price, status, campus_id) values (pg_temp.id(41), pg_temp.id(3), 'Still posted', 'other', 100, 'active', 'fulafia');
alter table saved_searches_x rename to saved_searches;
select pg_temp.ok('a broken alert never stops a post', (select count(*)::text from marketplace_listings where id = pg_temp.id(41)), '1');

-- 5,000 saved searches
set session_replication_role = replica;
insert into saved_searches (user_id, campus_id, section, words) select pg_temp.id(1 + n % 4), 'fulafia', 'market', (array['iphone', 'table', 'cooker', 'laptop', 'sneakers'])[1 + n % 5] || ' brand' || n % 300 from generate_series(1, 5000) n;
set session_replication_role = origin;
create temp table took as select clock_timestamp() a;
insert into marketplace_listings (seller_id, title, category, description, location_text, price, status, campus_id) values (pg_temp.id(3), 'Samsung television 32 inch', 'electronics', repeat('Works well, sold because I am leaving school. ', 8), 'Gandu', 100, 'active', 'fulafia');
select 'note  posting with 5,000 saved searches took ' || round(extract(epoch from clock_timestamp() - a) * 1000) || ' ms' from took;
delete from saved_searches where words ~ ' brand\d+$';

-- Leaving Plaza
delete from profiles where id = pg_temp.id(1);
select pg_temp.ok('deleting an account takes all of it along', (select count(*)::text from wanted_posts where user_id = pg_temp.id(1)) || (select count(*) from saved_searches where user_id = pg_temp.id(1)) || (select count(*) from wanted_answers where wanted_id = pg_temp.id(50)), '000');
