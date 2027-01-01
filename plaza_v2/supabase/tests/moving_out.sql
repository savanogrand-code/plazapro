-- Runs after launch_sections.sql
\set ON_ERROR_STOP 1
-- columns the live tables have and the stub doesn't
alter table public.listings add column if not exists rent_period text default 'yearly', add column if not exists latitude double precision, add column if not exists longitude double precision, add column if not exists availability_date date,
  add column if not exists lodge_name text, add column if not exists location text, add column if not exists video_url text, add column if not exists tenant_id uuid, add column if not exists amenities text[] default '{}';
drop policy if exists "Listings are viewable by everyone." on public.listings; drop policy if exists "t see" on public.listings;
create policy "Active housing viewable by public" on public.listings for select using (status = 'active' or auth.uid() = owner_id or auth.uid() = tenant_id or public.is_admin());
begin;
\i moving_out.sql
commit;
begin;
\i moving_out.sql
commit;
create or replace function pg_temp.id(n int) returns uuid language sql as $$ select ('66000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid $$; -- 1 leaves, 2 buys, 3 verified host, 4 blocked by 1, 5 suspended, 6 other campus, 7 and 8 sell, 9 admin
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got is not distinct from want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ', want ' || coalesce(want, 'null') || ')' end $$;
create or replace function pg_temp.at(n int, t text) returns text language plpgsql as $$ declare r text; begin
  perform set_config('request.jwt.claims', '{"aal":"aal2","role":"authenticated"}', false);
  perform set_config('request.jwt.claim.sub', case when n = 0 then '' else pg_temp.id(n)::text end, false);
  if n = 0 then set local role anon; else set local role authenticated; end if;
  execute replace(t, '#', '66000000-0000-0000-0000-0000000000') into r; reset role; perform set_config('request.jwt.claim.sub', '', false); return r;
  exception when others then reset role; perform set_config('request.jwt.claim.sub', '', false); return case when sqlstate = '42501' then 'refused' else 'no: ' || sqlerrm end; end $$;
insert into auth.users (id, email) select pg_temp.id(n), 'mo' || n || '@x.co' from generate_series(1, 9) n;
set session_replication_role = replica;
insert into profiles (id, full_name) select pg_temp.id(n), 'P' || n from generate_series(1, 9) n on conflict (id) do nothing;
update profiles set full_name = 'P' || right(id::text, 1)::int, campus_id = 'fulafia', is_suspended = false, notifications_enabled = true, is_verified = false where id between pg_temp.id(1) and pg_temp.id(9);
update profiles set phone_number = '08031112222' where id = pg_temp.id(1);
update profiles set is_suspended = true where id = pg_temp.id(5);
update profiles set campus_id = 'ui' where id = pg_temp.id(6);
update profiles set is_verified = true where id = pg_temp.id(3);
update profiles set is_admin = true, role = 'super_admin' where id = pg_temp.id(9);
insert into user_kyc (user_id, status, kind) values (pg_temp.id(3), 'approved', 'host') on conflict (user_id) do update set status = 'approved', kind = 'host';
delete from marketplace_listings where campus_id = 'fulafia'; delete from listings where campus_id = 'fulafia'; delete from section_people;
update sections set status = 'on', who_see = 'everyone', who_post = case section when 'housing' then 'hosts' else 'everyone' end, approval = 'none', daily_limit = null, fee = null where campus_id = 'fulafia' and section in ('market', 'housing');
insert into listings (id, owner_id, title, category, rent_amount, address, photos, status, campus_id, lodge_name) values
  (pg_temp.id(30), pg_temp.id(3), 'Sunrise Lodge', 'self_contained', 150000, 'Gandu', '{}', 'rented', 'fulafia', 'Sunrise'), (pg_temp.id(31), pg_temp.id(7), 'Sunset Lodge', 'self_contained', 150000, 'Gandu', '{}', 'active', 'fulafia', 'Sunset');
insert into blocked_users (blocker_id, blocked_id) values (pg_temp.id(1), pg_temp.id(4));
set session_replication_role = origin;
create temp table pic as select 'https://res.cloudinary.com/drjomxmbv/image/upload/v1/plaza/x.jpg' u;
create or replace function pg_temp.things(n int) returns text language sql as $$ select (select jsonb_agg(jsonb_build_object('title', 'Thing ' || i, 'price', i * 1000, 'condition', 'good', 'category', 'furniture', 'photos', jsonb_build_array((select u from pic)))) from generate_series(1, n) i)::text $$;

-- ── Moving out sale
select pg_temp.ok('visitors can''t post a sale', pg_temp.at(0, format('select post_moving(current_date + 5, %L)', pg_temp.things(3))), 'refused');
select pg_temp.ok('tables stay closed', pg_temp.at(1, 'select count(*) from moving_sales') || pg_temp.at(1, 'select count(*) from moving_asks') || pg_temp.at(1, 'select count(*) from room_takeovers') || pg_temp.at(1, 'select count(*) from friday_deals'), repeat('refused', 4));
select pg_temp.ok('one thing isn''t a sale', pg_temp.at(1, format('select post_moving(current_date + 5, %L)', pg_temp.things(1))), 'no: Add between 2 and 20 things.');
select pg_temp.ok('nor is nonsense', pg_temp.at(1, 'select post_moving(current_date + 5, ''{}'')') || pg_temp.at(1, 'select post_moving(current_date + 5, null)'), repeat('no: Add between 2 and 20 things.', 2));
select pg_temp.ok('a day that has gone', pg_temp.at(1, format('select post_moving(current_date - 2, %L)', pg_temp.things(3))), 'no: Choose a pickup day in the next 3 months.');
select pg_temp.ok('everything can''t cost more than the parts', pg_temp.at(1, format('select post_moving(current_date + 5, %L, null, null, 6000)', pg_temp.things(3))), 'no: The price for everything should be lower than the prices added up.');
select pg_temp.ok('each thing follows the market''s rules', pg_temp.at(1, 'select post_moving(current_date + 5, ''[{"title":"Bed","price":5},{"title":"Fan","price":6}]'')'), 'no: Add at least one photo.');
select pg_temp.ok('and nothing is left behind when one fails', (select count(*)::text from moving_sales), '0');
select pg_temp.ok('suspended people can''t', pg_temp.at(5, format('select post_moving(current_date + 5, %L)', pg_temp.things(3))), 'no: Your account is suspended, so you can''t post.');
create temp table made as select pg_temp.at(1, format('select post_moving(current_date + 5, %L, '' Gandu '', ''Leaving soon'', 5000)', pg_temp.things(3)))::uuid s;
select pg_temp.ok('a sale goes up with its things', (select concat_ws('|', s.location, s.all_price, s.campus_id, s.status, count(*), min(m.location_text), min(m.status)) from moving_sales s join marketplace_listings m on m.sale_id = s.id where s.id = (select s from made) group by s.id), 'Gandu|5000|fulafia|active|3|Gandu|active');
select pg_temp.ok('one sale at a time', pg_temp.at(1, format('select post_moving(current_date + 5, %L)', pg_temp.things(3))), 'no: You already have a moving out sale up. Add to that one.');
select pg_temp.ok('visitors see it', pg_temp.at(0, 'select x ->> ''left'' || (x ->> ''total'') || (x ->> ''all_price'') || (x ->> ''state'') from moving_out(''fulafia'') x'), '360005000live');
select pg_temp.ok('and its page', pg_temp.at(0, 'select jsonb_array_length(moving_one(''' || (select s from made) || ''') -> ''items'')'), '3');
select pg_temp.ok('nothing private in it', (select string_agg(k, ',' order by k) from jsonb_object_keys((select moving_json(x) from moving_sales x limit 1)) k), 'all_price,area,campus_id,created_at,id,left,name,names,note,photo,photos,pickup_day,sold,state,total,user_id,verified');
select pg_temp.ok('not for someone blocked', pg_temp.at(4, 'select count(*) from moving_out(''fulafia'')') || coalesce(pg_temp.at(4, 'select moving_one(''' || (select s from made) || ''')'), '-'), '0-');
select pg_temp.ok('someone else''s item can''t join', pg_temp.at(2, format('insert into marketplace_listings (seller_id, title, price, condition, category, photos, campus_id, sale_id) values (auth.uid(), ''Bag'', 5, ''good'', ''other'', %L, ''fulafia'', %L)', array[(select u from pic)], (select s from made))), 'no: That moving out sale has ended.');
select pg_temp.at(1, format('insert into marketplace_listings (seller_id, title, price, condition, category, photos, campus_id, sale_id) values (auth.uid(), ''Kettle'', 500, ''good'', ''other'', %L, ''fulafia'', %L) returning status', array[(select u from pic)], (select s from made))) = 'active' as t \gset
select pg_temp.ok('mine can', :'t', 't');

select pg_temp.ok('not your own', pg_temp.at(1, 'select ask_for_all(''' || (select s from made) || ''')'), 'no: This is your own sale.');
select pg_temp.ok('visitors can''t ask', pg_temp.at(0, 'select ask_for_all(''' || (select s from made) || ''')'), 'refused');
select pg_temp.ok('nor someone blocked', pg_temp.at(4, 'select ask_for_all(''' || (select s from made) || ''')'), 'no: You can''t contact this person.');
create temp table chat as select pg_temp.at(2, 'select ask_for_all(''' || (select s from made) || ''')') c;
select pg_temp.ok('a buyer asks for everything', (select content from messages where conversation_id::text = (select c from chat)), 'I want everything in your moving out sale: Thing 3, Thing 2, Thing 1 and 1 more, for ₦5,000. Is it all still there?');
select pg_temp.ok('asking twice says it once', (pg_temp.at(2, 'select ask_for_all(''' || (select s from made) || ''')') = (select c from chat))::text || (select count(*) from messages where conversation_id::text = (select c from chat)), 'true1');
select pg_temp.ok('the seller sees how many asked, others don''t', pg_temp.at(1, 'select moving_one(''' || (select s from made) || ''') ->> ''asks''') || coalesce(pg_temp.at(2, 'select moving_one(''' || (select s from made) || ''') ->> ''asks'''), '-') || pg_temp.at(2, 'select moving_one(''' || (select s from made) || ''') ->> ''asked'''), '1-true');
update marketplace_listings set status = 'sold' where sale_id = (select s from made) and title = 'Thing 3';
select pg_temp.ok('once one is sold, the price for everything goes', pg_temp.at(0, 'select concat_ws(''|'', x ->> ''left'', x ->> ''sold'', coalesce(x ->> ''all_price'', ''-'')) from moving_out(''fulafia'') x'), '3|1|-');
select pg_temp.ok('only the seller changes it', pg_temp.at(2, 'select change_moving(''' || (select s from made) || ''', current_date + 9)'), 'no: That moving out sale has ended.');
select pg_temp.at(1, 'select change_moving(''' || (select s from made) || ''', current_date + 9, ''Maraba'')') is null;
select pg_temp.ok('the day changes', (select (pickup_day - current_date) || location from moving_sales), '9Maraba');

-- A report takes the sale and its things down, and the team can put the same ones back
select pg_temp.ok('it can be reported', (select title from reported_thing('moving', (select s from made))), 'Moving out sale');
select console.take_down('moving', (select s from made)) is null;
select pg_temp.ok('down with its things', (select s.status || string_agg(m.status, ',' order by m.title) from moving_sales s join marketplace_listings m on m.sale_id = s.id group by s.id), 'rejecteddelisted,delisted,delisted,sold');
select pg_temp.ok('the team''s page knows it', (select state || title from console.posts where kind = 'moving'), 'downMoving out sale');
select moving_down((select s from made), false) is null;
select pg_temp.ok('and back', (select s.status || string_agg(m.status, ',' order by m.title) from moving_sales s join marketplace_listings m on m.sale_id = s.id group by s.id), 'activeactive,active,active,sold');
select pg_temp.ok('nobody else can', pg_temp.at(1, 'select moving_down(''' || (select s from made) || ''', true)'), 'refused');
select pg_temp.at(2, 'select end_moving(''' || (select s from made) || ''', ''down'')') is null;
select pg_temp.ok('only the seller ends it', (select status from moving_sales), 'active');
select pg_temp.at(1, 'select end_moving(''' || (select s from made) || ''', ''down'')') is null;
select pg_temp.ok('the rest comes down', (select string_agg(status, ',' order by title) from marketplace_listings where sale_id = (select s from made)), 'archived,archived,archived,sold');
select pg_temp.ok('and the page closes for others', pg_temp.at(0, 'select count(*) from moving_out(''fulafia'')') || coalesce(pg_temp.at(0, 'select moving_one(''' || (select s from made) || ''')'), '-'), '0-');

-- ── Take over a room
create or replace function pg_temp.room(extra text, price int default 60000) returns text language sql as $$ select format('select post_takeover(''Quiet room near gate'', ''single_room'', %s, current_date, current_date + 150, ''Gandu'', %L, ''Water runs''%s)', price, array[(select u from pic)], extra) $$;
select pg_temp.ok('visitors can''t', pg_temp.at(0, pg_temp.room('')), 'refused');
select pg_temp.ok('it needs a landlord', pg_temp.at(1, pg_temp.room('')), 'no: Who is the landlord or caretaker?');
select pg_temp.ok('with a real number', pg_temp.at(1, pg_temp.room(', p_landlord => ''Mr Ade'', p_phone => ''12345''')), 'no: Check the landlord''s phone number.');
select pg_temp.ok('that isn''t your own', pg_temp.at(1, pg_temp.room(', p_landlord => ''Mr Ade'', p_phone => ''+234 803 111 2222''')), 'no: That''s your own number. We need your landlord''s.');
select pg_temp.ok('only a verified host can be asked here', pg_temp.at(1, pg_temp.room(', p_lodge => ''#31''')), 'no: We can''t ask that landlord here. Type their name and number instead.');
select pg_temp.ok('lodges with a verified host can be found, rented ones too', pg_temp.at(1, 'select string_agg(title, '','') from lodges_here(''sun'')') || coalesce(pg_temp.at(0, 'select count(*) from lodges_here(''sun'')'), '-'), 'Sunrise Lodgerefused');
create temp table room1 as select pg_temp.at(1, pg_temp.room(', p_lodge => ''#30'''))::uuid r;
select pg_temp.ok('it waits', (select status || rent_period || coalesce(is_verified::text, '') from listings where id = (select r from room1)), 'pending_approvaltakeoverfalse');
select pg_temp.ok('nobody else sees it', pg_temp.at(2, 'select count(*) from listings where id = ''' || (select r from room1) || '''') || coalesce(pg_temp.at(2, 'select takeover(''' || (select r from room1) || ''')'), '-'), '0-');
select pg_temp.ok('the host is asked', (select title || (data ->> 'route' = '/takeover/' || (select r from room1)) from notifications where user_id = pg_temp.id(3)), 'Do you agree to this?true');
select pg_temp.ok('and sees what it is', pg_temp.at(3, 'select concat_ws(''|'', x ->> ''state'', x ->> ''mine'', x ->> ''name'', coalesce(x ->> ''landlord'', ''-'')) from takeover(''' || (select r from room1) || ''') x'), 'waiting|false|P1|-');
select pg_temp.at(1, 'update listings set status = ''active'' where id = ''' || (select r from room1) || ''' returning 1') is null;
select pg_temp.ok('the one leaving can''t skip it', (select status from listings where id = (select r from room1)), 'pending_approval');
select pg_temp.ok('nor answer for the host', pg_temp.at(1, 'select answer_takeover(''' || (select r from room1) || ''', true)') || pg_temp.at(1, 'select set_takeover(''' || (select r from room1) || ''', true)'), 'no: There''s nothing to answer here any more.no: This room can''t go back up.');
select pg_temp.ok('the queue leaves it with the host for 3 days', pg_temp.at(9, 'select count(*) from waiting_posts(''fulafia'') where section = ''housing'''), '0');
update room_takeovers set created_at = now() - interval '4 days';
select pg_temp.ok('then the team calls', pg_temp.at(9, 'select (about like ''ROOM TAKEOVER%hasn''''t answered%Water runs'')::text from waiting_posts(''fulafia'') where section = ''housing'''), 'true');
select pg_temp.ok('one room at a time', pg_temp.at(1, pg_temp.room(', p_lodge => ''#30''')), 'no: You already have a room up for someone to take over.');
select pg_temp.at(3, 'select answer_takeover(''' || (select r from room1) || ''', true)') is null;
select pg_temp.ok('the host agrees and it''s up', (select l.status || t.agreed_by from listings l join room_takeovers t on t.listing_id = l.id where l.id = (select r from room1)), 'activehost');
select pg_temp.ok('visitors see it', pg_temp.at(0, 'select title from listings where takeover_until is not null'), 'Quiet room near gate');
select pg_temp.ok('the one leaving hears', (select string_agg(title, ',') from notifications where user_id = pg_temp.id(1) and type = 'system'), 'Your room is up');
select pg_temp.at(1, 'update listings set title = ''Nice quiet room'', rent_amount = 55000, address = ''Lagos'', takeover_until = current_date + 700, rent_period = ''yearly'' where id = ''' || (select r from room1) || ''' returning 1') = '1' as t \gset
select pg_temp.ok('words and price can change, what was agreed can''t', (select concat_ws('|', title, rent_amount, address, takeover_until - current_date, rent_period) from listings where id = (select r from room1)), 'Nice quiet room|55000|Gandu|150|takeover');
select pg_temp.at(1, 'update listings set status = ''archived'' where id = ''' || (select r from room1) || ''' returning 1') = '1' as t \gset
select pg_temp.at(1, 'select set_takeover(''' || (select r from room1) || ''', true)') is null;
select pg_temp.ok('down and up again without asking twice', (select status from listings where id = (select r from room1)), 'active');
update listings set takeover_until = current_date - 1 where id = (select r from room1);
select pg_temp.ok('gone when the months are over', pg_temp.at(0, 'select count(*) from listings where takeover_until is not null') || pg_temp.at(1, 'select count(*) from listings where takeover_until is not null'), '01');
select plaza_nightly() is not null;
select pg_temp.ok('and the night puts it away', (select status from listings where id = (select r from room1)), 'archived');
select pg_temp.ok('a host''s own lodge can''t pose as one', pg_temp.at(3, format('insert into listings (owner_id, title, category, rent_amount, rent_period, address, photos, campus_id, takeover_until) values (auth.uid(), ''Big lodge'', ''apartment'', 5, ''takeover'', ''Gandu'', %L, ''fulafia'', current_date + 90) returning coalesce(takeover_until::text, ''none'') || rent_period', array[(select u from pic)])), 'noneyearly');
select pg_temp.ok('students still can''t post a lodge', pg_temp.at(2, format('insert into listings (owner_id, title, category, rent_amount, address, photos, campus_id) values (auth.uid(), ''Big lodge'', ''apartment'', 5, ''Gandu'', %L, ''fulafia'') returning status', array[(select u from pic)])), 'no: Only verified hosts and landlords can post here. Get verified as a host first.');

create temp table room2 as select pg_temp.at(2, pg_temp.room(', p_landlord => ''Mr Ade'', p_phone => ''0803 111 9999'''))::uuid r;
select pg_temp.ok('a landlord who isn''t here goes to the queue', pg_temp.at(9, 'select about from waiting_posts(''fulafia'') where section = ''housing'''), 'ROOM TAKEOVER, rent paid until ' || to_char(current_date + 150, 'FMDD Mon YYYY') || '. Call the landlord first: Mr Ade, 08031119999. Approve only if they agree. Water runs');
select pg_temp.at(9, 'select review_post(''housing'', ''' || (select r from room2) || ''', true)') is not null as t \gset
select pg_temp.ok('the team approves, and the number is cleared', (select l.status || t.agreed_by || coalesce(t.landlord_phone, '-') from listings l join room_takeovers t on t.listing_id = l.id where l.id = (select r from room2)), 'activeteam-');
create temp table room3 as select pg_temp.at(7, pg_temp.room(', p_lodge => ''#30'''))::uuid r;
select pg_temp.at(3, 'select answer_takeover(''' || (select r from room3) || ''', false)') is null;
select pg_temp.ok('a no keeps it away', (select l.status || (t.refused_at is not null) from listings l join room_takeovers t on t.listing_id = l.id where l.id = (select r from room3)) || pg_temp.at(7, 'select set_takeover(''' || (select r from room3) || ''', true)'), 'archivedtrueno: This room can''t go back up.');

-- ── Friday Drop. The clock is set by hand here
create or replace function friday_now() returns timestamptz language sql stable as $$ select '2027-01-06 12:00+01'::timestamptz $$; -- a Wednesday
insert into marketplace_listings (id, seller_id, title, category, price, condition, photos, status, campus_id) select pg_temp.id(40 + n), pg_temp.id(case when n < 7 then 7 else 8 end), 'Deal ' || n, case when n = 7 then 'books' else 'fashion' end, 10000, 'good', '{}', 'active', 'fulafia' from generate_series(1, 7) n;
select pg_temp.ok('it starts off', pg_temp.at(0, 'select friday_drop(''fulafia'')') || pg_temp.at(7, 'select line_up(''#41'', 5000)'), '{"on": false}no: The Friday Drop isn''t on right now.');
select pg_temp.ok('only an admin turns it on', pg_temp.at(7, 'select set_friday(true, 2)') || pg_temp.at(0, 'select set_friday(true, 2)') || pg_temp.at(7, 'select friday_admin()'), 'refusedrefusedrefused');
select pg_temp.at(9, 'select set_friday(true, 3, ''fulafia'')') is null;
select pg_temp.ok('on, for Friday at 6', pg_temp.at(0, 'select concat_ws(''|'', x ->> ''live'', x ->> ''ready'', x ->> ''waiting'', (x ->> ''opens'')::timestamptz = ''2027-01-08 18:00+01'') from friday_drop(''fulafia'') x'), 'false|false|0|t');
select pg_temp.ok('a real discount', pg_temp.at(7, 'select line_up(''#41'', 9500)'), 'no: Take at least 10% off. ₦9,000 or less.');
select pg_temp.ok('on your own item', pg_temp.at(8, 'select line_up(''#41'', 5000)') || pg_temp.at(0, 'select line_up(''#41'', 5000)'), 'no: Choose one of your own items that is up now.refused');
select count(pg_temp.at(7, format('select line_up(''#4%s'', 5000)', n))) from generate_series(1, 5) n;
select pg_temp.ok('five each', pg_temp.at(7, 'select line_up(''#46'', 5000)'), 'no: You can line up 5 things for one Friday.');
select pg_temp.at(7, 'select leave_line(''#45'')') is null;
select pg_temp.ok('waiting, and still secret', pg_temp.at(0, 'select concat_ws(''|'', x ->> ''waiting'', x ->> ''ready'', x ->> ''kinds'', x ->> ''deals'', x ->> ''mine'') from friday_drop(''fulafia'') x'), '4|true|["fashion"]|[]|[]');
select pg_temp.ok('the seller sees their own', pg_temp.at(7, 'select jsonb_array_length(friday_drop(''fulafia'') -> ''mine'')'), '4');
create or replace function friday_now() returns timestamptz language sql stable as $$ select '2027-01-08 18:00+01'::timestamptz $$;
select pg_temp.ok('at 6 they open together', pg_temp.at(0, 'select concat_ws(''|'', x ->> ''live'', jsonb_array_length(x -> ''deals''), x -> ''deals'' -> 0 ->> ''deal'', x -> ''deals'' -> 0 ->> ''was'', (x ->> ''ends'')::timestamptz = ''2027-01-10 18:00+01'') from friday_drop(''fulafia'') x'), 'true|4|5000|10000|t');
update marketplace_listings set status = 'sold' where id = pg_temp.id(41); update marketplace_listings set price = 4000 where id = pg_temp.id(42);
select pg_temp.ok('a sold one stays in the list, a cheaper item is no deal', pg_temp.at(0, 'select (x ->> ''live'') || jsonb_array_length(x -> ''deals'') from friday_drop(''fulafia'') x'), 'true3');
select pg_temp.at(8, 'select line_up(''#47'', 8000)') is null;
select pg_temp.ok('who joins now is for next Friday', (select drop_on::text from friday_deals where seller_id = pg_temp.id(8)), '2027-01-15');
create or replace function friday_now() returns timestamptz language sql stable as $$ select '2027-01-10 18:00+01'::timestamptz $$;
select pg_temp.ok('over on Sunday at 6', pg_temp.at(0, 'select concat_ws(''|'', x ->> ''live'', x ->> ''waiting'', x ->> ''ready'', (x ->> ''opens'')::timestamptz = ''2027-01-15 18:00+01'') from friday_drop(''fulafia'') x'), 'false|1|false|t');
create or replace function friday_now() returns timestamptz language sql stable as $$ select '2027-01-15 19:00+01'::timestamptz $$;
select pg_temp.ok('too few deals: it doesn''t open', pg_temp.at(0, 'select concat_ws(''|'', x ->> ''live'', x ->> ''deals'') from friday_drop(''fulafia'') x'), 'false|[]');
select pg_temp.ok('the admin sees how it stands', pg_temp.at(9, 'select concat_ws(''|'', x ->> ''is_on'', x ->> ''least'', x ->> ''deals'') from jsonb_array_elements(friday_admin(''fulafia'')) x'), 'true|3|0');
create or replace function friday_now() returns timestamptz language sql stable set search_path = '' as $$ select now() $$;
select pg_temp.ok('inside functions stay inside', string_agg(distinct pg_temp.at(1, q), ','), 'refused') from unnest(array['select moving_json(null)', 'select moving_open(null)', 'select is_host(auth.uid())', 'select takeover_note(auth.uid())', 'select friday_count(''fulafia'', current_date)', 'select takeover_with_host(auth.uid())']) q;
delete from auth.users where id = pg_temp.id(1); delete from profiles where id = pg_temp.id(1);
select pg_temp.ok('an account can still be deleted', (select count(*)::text from moving_sales where user_id = pg_temp.id(1)), '0');
insert into campuses (id, name, is_active) values ('moveu', 'Move U', false);
select pg_temp.ok('a new campus starts like the others', (select string_agg(concat_ws(' ', section, status, approval, fee), ',' order by section) from sections where campus_id = 'moveu'),
  'events soon first 1000,food soon every,housing on none,market on none,roommates on none,services soon every 500,study soon every');
