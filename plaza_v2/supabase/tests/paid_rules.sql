-- As on the live server
create table if not exists payments (id uuid primary key default gen_random_uuid(), user_id uuid not null, reference text not null unique, amount int not null, purpose text not null default 'x', metadata jsonb not null default '{}', status text not null default 'pending', channel text, paid_at timestamptz, created_at timestamptz not null default now());
alter table payments enable row level security; grant all on payments, transactions to anon, authenticated;
create policy "Authenticated users can create payments" on payments for insert with check (auth.uid() = user_id);
create policy "Users and Admins can update payments" on payments for update using (auth.uid() = user_id or is_admin());
create policy "Users can view own payments" on payments for select using (auth.uid() = user_id or is_admin());
create policy "Organizers and admins delete events" on campus_events for delete using (auth.uid() = organizer_id or is_admin());
alter table event_tickets add constraint uq_event_tickets_payment_ref unique (payment_reference);

-- O organizer, B buyer, X stranger, M admin
create or replace function pg_temp.id(p text) returns uuid language sql as $$ select ('b0000000-0000-0000-0000-00000000000' || case p when 'O' then 'a' when 'B' then 'b' when 'X' then 'c' else 'd' end)::uuid $$;
insert into auth.users (id, email) select pg_temp.id(p), 'paid' || p || '@x.co' from unnest(array['O','B','X','M']) p;
update profiles set full_name = 'Paid ' || right(id::text, 1), campus_id = 'fulafia', is_suspended = false, role = case when id = pg_temp.id('M') then 'admin' else 'user' end, is_admin = id = pg_temp.id('M') where id::text like 'b0000000-%';
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got = want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
create or replace function pg_temp.try(p text, q text) returns text language plpgsql as $$ declare n int; r text; begin
  perform set_config('request.jwt.claim.sub', case when p = '' then '' else pg_temp.id(p)::text end, false);
  if p = '' then set local role anon; elsif p <> 'S' then set local role authenticated; end if; if p = 'S' then perform set_config('request.jwt.claim.sub', '', false); set local role service_role; end if;
  if q ~* '^select|returning' then execute q into r; else execute q; get diagnostics n = row_count; r := n; end if; reset role; perform set_config('request.jwt.claim.sub', '', false); return r;
  exception when others then reset role; perform set_config('request.jwt.claim.sub', '', false); return case when sqlstate = '42501' then 'refused' else 'no: ' || sqlerrm end; end $$;
create or replace function pg_temp.post(n int) returns uuid language sql as $$ select ('b0000000-0000-0000-0000-0000000000f' || n)::uuid $$;
update sections set status = 'on', who_see = 'everyone', who_post = 'everyone', approval = case when section = 'food' then 'every' else 'none' end, daily_limit = null, fee = null where campus_id = 'fulafia';
set session_replication_role = replica;
insert into marketplace_listings (id, seller_id, title, description, category, photos, price, status, campus_id, is_featured, is_boosted, boost_expires_at) select pg_temp.post(n), pg_temp.id('O'), 'Fan ' || n, 'x', 'other', '{a}', 5, 'active', 'fulafia', n = 2, n = 2, case when n = 2 then now() - interval '1 day' end from generate_series(1, 3) n;
insert into listings (id, owner_id, title, photos, rent_amount, status, campus_id) values (pg_temp.post(4), pg_temp.id('O'), 'Room', '{a}', 5, 'active', 'fulafia');
insert into roommate_requests (id, user_id, status, campus_id) values (pg_temp.post(5), pg_temp.id('O'), 'active', 'fulafia');
insert into campus_services (id, provider_id, title, status, campus_id) values (pg_temp.post(6), pg_temp.id('O'), 'Barber', 'active', 'fulafia');
insert into kitchen_chefs (id, user_id, name, status, campus_id) values (pg_temp.post(7), pg_temp.id('O'), 'Pot', 'active', 'fulafia');
insert into campus_events (id, organizer_id, title, venue, event_date, is_free, regular_price, status, campus_id, attendees_count, banner_url) values (pg_temp.post(9), pg_temp.id('O'), 'Before the share', 'Hall', now() + interval '1 day', false, 1000, 'active', 'fulafia', 0, '');
set session_replication_role = origin;
select pg_temp.ok('before: people can mark their own payment paid', pg_temp.try('X', format('insert into payments (user_id, reference, amount, status) values (%L, ''FAKE'', 1, ''success'')', pg_temp.id('X'))), '1');

\i paid_rules.sql
\i paid_rules.sql

select pg_temp.ok('not any more', pg_temp.try('X', format('insert into payments (user_id, reference, amount, status) values (%L, ''FAKE2'', 1, ''success'')', pg_temp.id('X'))) || pg_temp.try('X', 'update payments set status = ''success''') || pg_temp.try('X', 'select count(*) from payments'), 'refusedrefused1');
select pg_temp.ok('a boost that ended is off', (select is_featured || '/' || is_boosted from marketplace_listings where id = pg_temp.post(2)), 'false/false');

-- Prices
select pg_temp.ok('every campus has prices', (select count(*)::text from campuses c where not exists (select 1 from prices p where p.campus_id = c.id)), '0');
select pg_temp.ok('anyone can read them', pg_temp.try('', 'select jsonb_array_length(boosts) || ''/'' || ticket_percent from prices where campus_id = ''fulafia'''), '3/5.0');
select pg_temp.ok('only admins set them', pg_temp.try('O', 'select set_prices(null, ''[]'', 0)') || pg_temp.try('', 'select set_prices(null, ''[]'', 0)') || pg_temp.try('O', 'update prices set ticket_percent = 0'), 'refusedrefusedrefused');
select pg_temp.ok('bad prices are refused', (pg_temp.try('M', format('select set_prices(null, %L, 5)', b)) like 'no: %')::text, 'true') from unnest(array['[{"days":0,"price":500}]', '[{"days":3,"price":50}]', '[{"days":3,"price":500},{"days":3,"price":600}]', '[{"days":"x","price":500}]', '{}', '[{"price":500}]', 'null', '[{"days":2.5,"price":500}]']) b;
select pg_temp.ok('nor a share over half', (pg_temp.try('M', 'select set_prices(null, ''[]'', 51)') like 'no: %')::text, 'true');
select pg_temp.try('M', 'select set_prices(''fulafia'', ''[{"days":7,"price":1200},{"days":2,"price":300}]'', 5)');
select pg_temp.ok('one campus changed, in order, and on record', (select string_agg(b ->> 'days', ',') from prices, jsonb_array_elements(boosts) b where campus_id = 'fulafia') || (select count(*) from prices where boosts::text like '%1200%') || (select count(*) from admin_audit_logs where action = 'Changed prices'), '2,711');

-- Boosts
create function pg_temp.start(p text, s text, n int, days int, ref text) returns text language sql volatile as $$ select pg_temp.try('S', format('select amount || ''/'' || campus_id from start_boost(%L, %L, %L, %s, %L)', pg_temp.id(p), s, pg_temp.post(n), days, ref)) $$;
create function pg_temp.done(ref text, paid numeric) returns text language sql volatile as $$ select pg_temp.try('S', format('select confirm_boost(%L, %s)', ref, paid)) $$;
select pg_temp.ok('the app can''t confirm a boost itself', pg_temp.try('O', 'select confirm_boost(''X'', 1)') || pg_temp.try('O', format('select add_boost(''market'', %L, 5)', pg_temp.post(1))) || pg_temp.try('O', format('select start_boost(%L, ''market'', %L, 7, ''q'')', pg_temp.id('O'), pg_temp.post(1))), 'refusedrefusedrefused');
select pg_temp.ok('only your own post', pg_temp.start('X', 'market', 1, 7, 'B0'), 'no: We can''t find that post.');
select pg_temp.ok('only a price that exists', (pg_temp.start('O', 'market', 1, 14, 'B0') like 'no: The boost prices%')::text, 'true');
select pg_temp.ok('boost ' || s, pg_temp.start('O', s, n, 7, 'B-' || s) || ' ' || pg_temp.done('B-' || s, 1200), '1200/fulafia paid') from (values ('market', 1), ('housing', 4), ('roommates', 5), ('services', 6), ('food', 7), ('events', 9)) v(s, n);
select pg_temp.ok('a short payment does nothing', pg_temp.start('O', 'market', 3, 7, 'B-short') || pg_temp.done('B-short', 1) || (select featured_until is null from marketplace_listings where id = pg_temp.post(3)), '1200/fulafiashorttrue');
select pg_temp.ok('the same payment counts once', pg_temp.done('B-market', 1200) || (select round(extract(epoch from featured_until - now()) / 86400) from marketplace_listings where id = pg_temp.post(1)), 'paid7');
select pg_temp.start('O', 'market', 1, 2, 'B-more'), pg_temp.done('B-more', 300);
select pg_temp.ok('extending adds to what is left', (select round(extract(epoch from featured_until - now()) / 86400) || '/' || (boost_expires_at = featured_until) || '/' || is_featured from marketplace_listings where id = pg_temp.post(1)), '9/true/true');
select pg_temp.ok('all six are on top now, for everyone', pg_temp.try('', format('select (select count(boosted_at(t)) from marketplace_listings t where id = %L) + (select count(boosted_at(t)) from listings t where id = %L) + (select count(boosted_at(t)) from roommate_requests t where id = %L) + (select count(boosted_at(t)) from campus_services t where id = %L) + (select count(boosted_at(t)) from kitchen_chefs t where id = %L) + (select count(boosted_at(t)) from campus_events t where id = %L)',
  pg_temp.post(1), pg_temp.post(4), pg_temp.post(5), pg_temp.post(6), pg_temp.post(7), pg_temp.post(9))), '6');
select pg_temp.ok('nobody boosts for free', pg_temp.try('O', format('update campus_services set featured_until = now() + interval ''99 days'', bumped_at = now() + interval ''1 day'' where id = %L returning featured_until < now() + interval ''8 days'' and bumped_at <= now()', pg_temp.post(6))) || pg_temp.try('O', format('update roommate_requests set featured_until = ''infinity'' where id = %L returning featured_until < now() + interval ''8 days''', pg_temp.post(5))), 'truetrue');
update marketplace_listings set featured_until = now() - interval '1 minute' where id = pg_temp.post(1);
select pg_temp.ok('it ends by itself', (select (boosted_at(t) is null) || '' from marketplace_listings t where id = pg_temp.post(1)), 'true');
select pg_temp.try('O', format('insert into marketplace_listings (seller_id, title, description, category, photos, price, campus_id) values (%L, ''New fan'', ''x'', ''other'', array[''https://res.cloudinary.com/drjomxmbv/image/upload/v1/a.jpg''], 5, ''fulafia'')', pg_temp.id('O')));
select pg_temp.ok('the next post also switches it off for older apps', (select is_featured::text from marketplace_listings where id = pg_temp.post(1)), 'false');
select pg_temp.start('O', 'market', 3, 2, 'B-gone'); delete from marketplace_listings where id = pg_temp.post(3);
select pg_temp.ok('paid but the post is gone: marked for a refund', pg_temp.done('B-gone', 300), 'extra');
select pg_temp.ok('and it stays marked', (select status from boosts where reference = 'B-gone'), 'extra');
update marketplace_listings set status = 'archived' where id = pg_temp.post(1);
select pg_temp.ok('only live posts', pg_temp.start('O', 'market', 1, 7, 'B-x'), 'no: Only a post that is live can be boosted.');
select pg_temp.ok('admins can give one and end it', pg_temp.try('M', format('select admin_boost(''services'', %L, 3) > now() + interval ''9 days''', pg_temp.post(6))) || pg_temp.try('M', format('select admin_boost(''services'', %L, 0) is null', pg_temp.post(6))), 'truetrue');
select pg_temp.ok('and it is off', (select featured_until is null from campus_services where id = pg_temp.post(6))::text, 'true');
select pg_temp.ok('others can''t', pg_temp.try('O', format('select admin_boost(''services'', %L, 3)', pg_temp.post(6))), 'refused');
select pg_temp.ok('you see your own boosts only', pg_temp.try('X', 'select count(*) from boosts') || (pg_temp.try('O', 'select count(*) from boosts')::int > 5), '0true');

-- Ticket money
insert into campus_events (id, organizer_id, title, venue, event_date, is_free, regular_price, vip_price, status, campus_id, banner_url, ticket_percent) values (pg_temp.post(8), pg_temp.id('O'), 'Night', 'Hall', now() + interval '1 day', false, 1550, 5000, 'active', 'fulafia', '', 0);
create function pg_temp.buy(n int, ref text, amount int, kind text default 'regular') returns text language sql volatile as $$ select pg_temp.try('S', format('select ticket_type || price_paid from issue_paid_ticket(%L, %L, %L, ''Bola'', %L, %s, ''card'')', ref, pg_temp.post(n), pg_temp.id('B'), kind, amount)) $$;
create function pg_temp.money(p text, n int) returns text language sql volatile as $$ select pg_temp.try(p, format('select concat_ws(''/'', j->>''tickets'', j->>''gross'', j->>''plaza_share'', j->>''your_share'', j->>''paid_out'', j->>''owed'', j->>''state'') from my_event_money(%L) j', pg_temp.post(n))) $$;
create function pg_temp.pay(p text, amount int, ref text, num text default '0123456789') returns text language sql volatile as $$ select case when r ~ '^[0-9a-f-]{36}$' then 'paid' else r end from pg_temp.try(p, format('select mark_paid_out(%L, %s, %L, %L)', pg_temp.post(8), amount, num, ref)) r $$;
select pg_temp.ok('the share is fixed when the event is posted, by the server', (select ticket_percent::text from campus_events where id = pg_temp.post(8)), '5.0');
select pg_temp.ok('the organizer can''t lower it', pg_temp.try('O', format('update campus_events set ticket_percent = 0 where id = %L returning ticket_percent', pg_temp.post(8))), '5.0');
select pg_temp.ok('nothing sold yet', pg_temp.money('O', 8), '0/0/0/0/0/0/nothing');
select pg_temp.ok('a paid ticket', pg_temp.buy(8, 'T1', 1550) || pg_temp.buy(8, 'T1', 1550) || pg_temp.buy(8, 'T2', 5000, 'vip'), 'regular1550regular1550vip5000');
select pg_temp.ok('one ticket for each payment, counted once', (select count(*) from event_tickets where event_id = pg_temp.post(8)) || '/' || (select attendees_count from campus_events where id = pg_temp.post(8)), '2/2');
select pg_temp.ok('people can''t make their own', pg_temp.try('B', format('select issue_paid_ticket(''T9'', %L, %L, ''x'', ''vip'', 1, ''card'')', pg_temp.post(8), pg_temp.id('B'))), 'refused');
select pg_temp.ok('no event, no silence: Paystack is told', pg_temp.buy(1, 'T8', 5), 'no: The event is gone');
select pg_temp.try('M', 'select set_prices(''fulafia'', ''[]'', 20)'); select pg_temp.buy(8, 'T3', 1000);
select pg_temp.ok('a new share doesn''t change events already posted', pg_temp.money('O', 8), '3/7550/378/7172/0/7172/waiting');
select pg_temp.ok('events from before the share give all of it', pg_temp.buy(9, 'T4', 1000) || pg_temp.money('O', 9), 'regular10001/1000/0/1000/0/1000/waiting');
select pg_temp.ok('only the organizer sees it', pg_temp.money('X', 8) || pg_temp.money('', 8) || pg_temp.try('O', 'select count(*) from ticket_sales') || pg_temp.try('O', 'select count(*) from event_money()'), 'refusedrefusedrefusedrefused');
select pg_temp.ok('an event with buyers can''t be deleted', pg_temp.try('O', format('delete from campus_events where id = %L', pg_temp.post(8))) || pg_temp.try('M', format('delete from campus_events where id = %L', pg_temp.post(8))), repeat('no: People bought tickets for this event, so it can''t be deleted.', 2));
select pg_temp.ok('nor moved earlier to be paid sooner', (pg_temp.try('O', format('update campus_events set event_date = now() - interval ''3 days'' where id = %L', pg_temp.post(8))) like 'no: People already%')::text, 'true');
select pg_temp.ok('too early to pay', pg_temp.pay('M', 7172, 'REF-1'), 'no: Wait until a day after the event.');
update campus_events set event_date = now() - interval '2 days' where id = pg_temp.post(8);
select pg_temp.ok('no bank details yet', split_part(pg_temp.money('O', 8), '/', 7) || pg_temp.pay('M', 7172, 'REF-1'), 'no_bankno: The organizer hasn''t added bank details yet.');
select pg_temp.ok('bank details are checked', (pg_temp.try('O', 'select set_payout_account(''GTBank'', ''123'', ''Ada Obi'')') || pg_temp.try('', 'select set_payout_account(''GTBank'', ''0123456789'', ''Ada Obi'')')), 'no: An account number has 10 digits.refused');
select pg_temp.try('O', 'select set_payout_account(''GTBank'', ''0123 456789'', ''Ada Obi'')');
select pg_temp.ok('and private', pg_temp.try('O', 'select account_number from payout_accounts') || pg_temp.try('X', 'select count(*) from payout_accounts') || pg_temp.try('', 'select count(*) from payout_accounts') || pg_temp.try('O', 'update payout_accounts set bank = ''x'''), '01234567890refusedrefused');
select pg_temp.ok('the admin sees what to pay, others don''t', pg_temp.try('M', 'select concat_ws(''/'', e->>''state'', e->>''owed'', e->>''account_number'', e->>''organizer'') from jsonb_array_elements(admin_payouts(''fulafia'')->''events'') e where e->>''title'' = ''Night''') || pg_temp.try('O', 'select admin_payouts(null)') || pg_temp.try('M', 'select jsonb_array_length(admin_payouts(''ui'')->''events'')'), 'ready/7172/0123456789/Paid arefused0');
update event_tickets set status = 'cancelled' where payment_reference = 'T3';
select pg_temp.ok('a cancelled ticket isn''t paid out', pg_temp.money('O', 8), '2/6550/328/6222/0/6222/ready');
select pg_temp.ok('an old amount or account is refused', (pg_temp.pay('M', 7172, 'REF-1') like 'no: The amount is now%') || '/' || (pg_temp.pay('M', 6222, 'REF-1', '9999999999') like 'no: The bank details changed%') || '/' || pg_temp.pay('O', 6222, 'REF-1') || '/' || pg_temp.pay('M', 6222, ' '), 'true/true/refused/no: Type the reference of the bank transfer.');
select pg_temp.ok('paid once', pg_temp.pay('M', 6222, 'REF-1') || pg_temp.pay('M', 6222, 'REF-2') || pg_temp.money('O', 8), 'paidno: Nothing is left to pay for this event.2/6550/328/6222/6222/0/paid');
select pg_temp.ok('the organizer is told, and it is on record', (select count(*) from notifications where user_id = pg_temp.id('O') and body = 'We sent ₦6,222 for "Night" to your GTBank account ending 6789.') || '/' || (select count(*) from admin_audit_logs where action = 'Paid an organizer') || '/' || pg_temp.try('M', 'select admin_payouts(null)->''done''->0->>''bank_reference'''), '1/1/REF-1');
select pg_temp.buy(8, 'T5', 1550);
select pg_temp.ok('a late ticket is owed on its own', pg_temp.money('O', 8) || pg_temp.pay('M', 1472, 'ref-1'), '3/8100/406/7694/6222/1472/readyno: That transfer reference is already recorded.');
update campus_events set status = 'archived' where id = pg_temp.post(8);
select pg_temp.ok('a closed event needs a look first', split_part(pg_temp.money('O', 8), '/', 7), 'check');
delete from event_tickets where payment_reference = 'T5';
select pg_temp.ok('a buyer''s deleted account doesn''t cost the organizer', split_part(pg_temp.money('O', 8), '/', 6), '1472');
select pg_temp.try('O', 'select set_payout_account(''Opay'', ''9876543210'', ''Ada Obi'')');
select pg_temp.ok('changed bank details are announced', (select count(*)::text from notifications where user_id = pg_temp.id('O') and title = 'Your bank details changed'), '1');
select pg_temp.ok('settings survive a second run', (select ticket_percent::text from prices where campus_id = 'fulafia'), '20.0');

-- The lost dish
delete from food_items f where not exists (select 1 from kitchen_chefs k where k.id = f.kitchen_id);
alter table food_items disable trigger user; insert into food_items (id, kitchen_id, name) values ('f1a00001-0000-0000-0000-000000000008', 'c1a00001-0000-0000-0000-000000000004', 'Lost'), (gen_random_uuid(), pg_temp.post(7), 'Kept'); alter table food_items enable trigger user;
\i fix_lost_dish.sql
\i fix_lost_dish.sql
select pg_temp.ok('only the lost dish is gone', (select count(*) filter (where name = 'Lost') || '/' || count(*) filter (where name = 'Kept') from food_items), '0/1');
delete from kitchen_chefs where id = pg_temp.post(7);
select pg_temp.ok('dishes go away with their kitchen', (select count(*)::text from food_items where name = 'Kept'), '0');
