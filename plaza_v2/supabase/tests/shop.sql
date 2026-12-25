-- Runs after stage2.sql
\set ON_ERROR_STOP 1
begin;
\i shop.sql
commit;
begin;
\i shop.sql
commit;
create or replace function pg_temp.id(n int) returns uuid language sql as $$ select ('53000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid $$; -- 1 buyer, 2 seller, 3 another seller, 4 on hold
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got is not distinct from want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
create or replace function pg_temp.try(n int, q text) returns text language plpgsql as $$ declare r text; begin
  perform set_config('request.jwt.claim.sub', case when n = 0 then '' else pg_temp.id(n)::text end, false);
  if n = 0 then set local role anon; else set local role authenticated; end if;
  execute q into r; reset role; perform set_config('request.jwt.claim.sub', '', false); return r;
  exception when others then reset role; perform set_config('request.jwt.claim.sub', '', false); return case when sqlstate = '42501' then 'refused' else 'no: ' || sqlerrm end; end $$;
insert into auth.users (id, email) select pg_temp.id(n), 'shop' || n || '@x.co' from generate_series(1, 50) n;
set session_replication_role = replica;
insert into profiles (id, full_name) select pg_temp.id(n), 'P' || n from generate_series(1, 50) n on conflict (id) do nothing;
update profiles set is_suspended = true where id = pg_temp.id(4);
insert into marketplace_listings (id, seller_id, status) values (pg_temp.id(900), pg_temp.id(2), 'active');
set session_replication_role = origin;

select pg_temp.ok('nobody starts with WhatsApp on', pg_temp.try(0, format('select shop(%L)', pg_temp.id(2))), format('{"id": "%s", "link": null, "whatsapp": false}', pg_temp.id(2)));
select pg_temp.ok('a number has to be whole', pg_temp.try(2, $$select set_shop_whatsapp('0803', true)$$), 'no: Enter a full phone number.');
select pg_temp.ok('and there has to be one', pg_temp.try(2, $$select set_shop_whatsapp(null, true)$$), 'no: Enter a full phone number.');
select pg_temp.ok('saved while still off', pg_temp.try(2, $$select set_shop_whatsapp('+234 803 123 4567', false)$$), '');
select pg_temp.ok('off means off', pg_temp.try(1, format('select open_whatsapp(%L)', pg_temp.id(2))), 'no: They don''t take WhatsApp messages any more. Write to them here on Plaza.');
select pg_temp.ok('turned on', pg_temp.try(2, $$select set_shop_whatsapp('2348031234567', true)$$), '');
select pg_temp.ok('visitors see that it''s on, not the number', pg_temp.try(0, format('select shop(%L)', pg_temp.id(2))), format('{"id": "%s", "link": null, "whatsapp": true}', pg_temp.id(2)));
select pg_temp.ok('visitors can''t open it', pg_temp.try(0, format('select open_whatsapp(%L)', pg_temp.id(2))), 'refused');
select pg_temp.ok('nor read the tables', pg_temp.try(0, 'select whatsapp from shops limit 1'), 'refused');
select pg_temp.ok('nor can someone signed in', pg_temp.try(1, 'select whatsapp from shops limit 1'), 'refused');
select pg_temp.ok('nor write there', pg_temp.try(1, format('insert into shop_links values (''x-y'', %L) returning link', pg_temp.id(1))), 'refused');
select pg_temp.ok('nor see who opened what', pg_temp.try(2, 'select count(*) from whatsapp_opens'), 'refused');
select pg_temp.ok('a buyer opens it', pg_temp.try(1, format('select open_whatsapp(%L, %L)', pg_temp.id(2), pg_temp.id(900))), '2348031234567');
select pg_temp.ok('again the same day counts once', pg_temp.try(1, format('select open_whatsapp(%L, %L)', pg_temp.id(2), pg_temp.id(900))), '2348031234567');
select pg_temp.ok('one row', (select count(*)::text from whatsapp_opens), '1');
select pg_temp.ok('a made-up post counts for the profile', pg_temp.try(1, format('select open_whatsapp(%L, %L)', pg_temp.id(2), pg_temp.id(901))), '2348031234567');
select pg_temp.ok('and only there', (select string_agg(post_id::text, ',' order by post_id) from whatsapp_opens), '00000000-0000-0000-0000-000000000000,' || pg_temp.id(900));
select pg_temp.ok('opening your own doesn''t count', pg_temp.try(2, format('select open_whatsapp(%L)', pg_temp.id(2))), '2348031234567');
select pg_temp.ok('no row for it', (select count(*)::text from whatsapp_opens where viewer_id = pg_temp.id(2)), '0');
select pg_temp.ok('the seller sees one person', pg_temp.try(2, 'select my_shop()->>''opened'''), '1');
select pg_temp.ok('and their own number', pg_temp.try(2, 'select my_shop()->>''whatsapp'''), '2348031234567');
select pg_temp.ok('someone without a shop gets an empty one', pg_temp.try(1, 'select my_shop()'), '{"on": false, "link": null, "opened": 0, "whatsapp": null}');
insert into blocked_users (blocker_id, blocked_id) values (pg_temp.id(2), pg_temp.id(5));
select pg_temp.ok('blocked people can''t', pg_temp.try(5, format('select open_whatsapp(%L)', pg_temp.id(2))), 'no: You can''t contact this person.');
select pg_temp.ok('nor an account on hold', pg_temp.try(4, format('select open_whatsapp(%L)', pg_temp.id(2))), 'no: Your account is on hold.');
insert into shops (user_id, whatsapp, whatsapp_on) values (pg_temp.id(4), '2348000000004', true);
select pg_temp.ok('a shop on hold is gone', pg_temp.try(0, format('select shop(%L)', pg_temp.id(4))), null);
select pg_temp.ok('and its number too', pg_temp.try(1, format('select open_whatsapp(%L)', pg_temp.id(4))), 'no: They don''t take WhatsApp messages any more. Write to them here on Plaza.');
insert into shops (user_id, whatsapp, whatsapp_on) select pg_temp.id(n), '2348030000' || lpad(n::text, 3, '0'), true from generate_series(10, 45) n;
do $$ begin for n in 10..38 loop perform pg_temp.try(1, format('select open_whatsapp(%L)', pg_temp.id(n))); end loop; end $$;
select pg_temp.ok('30 sellers in a day', (select count(distinct owner_id)::text from whatsapp_opens where viewer_id = pg_temp.id(1)), '30');
select pg_temp.ok('not a 31st', pg_temp.try(1, format('select open_whatsapp(%L)', pg_temp.id(39))), 'no: That''s a lot of sellers for one day. Try again tomorrow, or write to them here on Plaza.');
select pg_temp.ok('but one from earlier today', pg_temp.try(1, format('select open_whatsapp(%L)', pg_temp.id(12))), '2348030000012');
update whatsapp_opens set day = current_date - 1 where viewer_id = pg_temp.id(1);
select pg_temp.ok('tomorrow again', pg_temp.try(1, format('select open_whatsapp(%L)', pg_temp.id(39))), '2348030000039');

select pg_temp.ok('a link name', pg_temp.try(2, $$select set_shop_link(' Jef-Gadgets ')$$), 'jef-gadgets');
select pg_temp.ok('finds the shop', pg_temp.try(0, $$select shop('JEF-gadgets')->>'id'$$), pg_temp.id(2)::text);
select pg_temp.ok('not twice', pg_temp.try(3, $$select set_shop_link('jef-gadgets')$$), 'no: That name is taken. Try another.');
select pg_temp.ok('strange letters', pg_temp.try(3, $$select set_shop_link('jef/../x')$$), 'no: Use 3 to 30 letters, numbers or dashes.');
select pg_temp.ok('too short', pg_temp.try(3, $$select set_shop_link('ab')$$), 'no: Use 3 to 30 letters, numbers or dashes.');
select pg_temp.ok('someone''s id as a name', pg_temp.try(3, format('select set_shop_link(%L)', pg_temp.id(2))), 'no: Use 3 to 30 letters, numbers or dashes.');
select pg_temp.ok('nobody plays Plaza', pg_temp.try(3, $$select set_shop_link('pla-za-support')$$), 'no: That name is not available. Try another.');
select pg_temp.ok('visitors have no shop', pg_temp.try(0, $$select set_shop_link('abc')$$), 'refused');
select pg_temp.ok('a new name', pg_temp.try(2, $$select set_shop_link('jef-phones')$$), 'jef-phones');
select pg_temp.ok('the old one still works', pg_temp.try(0, $$select shop('jef-gadgets')->>'link'$$), 'jef-phones');
select pg_temp.ok('and nobody else can take it', pg_temp.try(3, $$select set_shop_link('jef-gadgets')$$), 'no: That name is taken. Try another.');
select pg_temp.ok('its owner can go back', pg_temp.try(2, $$select set_shop_link('jef-gadgets')$$), 'jef-gadgets');
do $$ begin for n in 1..3 loop perform pg_temp.try(2, format('select set_shop_link(''jef-%s'')', n)); end loop; end $$;
select pg_temp.ok('five names at most', pg_temp.try(2, $$select set_shop_link('jef-6')$$), 'no: You have changed your link too many times. Use one of your earlier names.');
select pg_temp.ok('the number stays when the link changes', pg_temp.try(1, format('select open_whatsapp(%L)', pg_temp.id(2))), '2348031234567');
select pg_temp.ok('an unknown name', pg_temp.try(0, $$select shop('nobody-here')$$), null);
delete from profiles where id = pg_temp.id(2);
select pg_temp.ok('a deleted account leaves nothing', (select count(*)::text from (select user_id from shops union all select user_id from shop_links union all select owner_id from whatsapp_opens) x where user_id = pg_temp.id(2)), '0');
