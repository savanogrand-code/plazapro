-- The live tables this file works on
create table if not exists transactions (id text primary key, type text not null, status text, constraint t_type check (type = any (array['listing_boost'::text, 'event_ticket'::text])));
alter table listings add constraint l_status check (status = any (array['active'::text,'pending'::text,'rented'::text,'archived'::text,'rejected'::text,'delisted'::text]));
alter table admin_audit_logs add column if not exists campus_id text, add column if not exists target_id uuid; alter table admin_audit_logs alter column created_at set default now();
create table campus_services (id uuid primary key default gen_random_uuid(), provider_id uuid not null, provider_name text not null default 'x', provider_avatar text, is_provider_verified boolean not null default true, title text not null default 'S', description text not null default '', starting_price int not null default 1500, portfolio_photos text[] not null default '{}', phone text not null default '08000000000', whatsapp text not null default '2348000000000', rating numeric not null default 5, review_count int not null default 0, status text not null default 'active', created_at timestamptz not null default now(), campus_id text default 'fulafia');
create table kitchen_chefs (id uuid primary key default gen_random_uuid(), user_id uuid references profiles(id), campus_id text not null default 'fulafia', name text not null, kitchen_name text, lodge_name text, avatar_url text, phone_number text, whatsapp_number text, rating float default 4.8, reviews_count int default 0, delivery_fee int default 300, is_open boolean default true, specialty text, bio text default '', banner_url text, logo_url text, total_orders int default 0, created_at timestamptz not null default now());
create table food_items (id uuid primary key default gen_random_uuid(), kitchen_id uuid not null, kitchen_name text not null default 'L', lodge_location text not null default 'P', name text not null default 'D', price int not null default 1500, photo_url text not null default '', is_available boolean not null default true, created_at timestamptz not null default now(), vendor_id uuid, title text);
create function sync_food_item_aliases() returns trigger language plpgsql as $$ begin if new.kitchen_id is null then new.kitchen_id := new.vendor_id; end if; if new.vendor_id is null then new.vendor_id := new.kitchen_id; end if; return new; end $$;
create trigger trg_sync_food_item_aliases before insert or update on food_items for each row execute function sync_food_item_aliases();
do $$ declare t text; begin foreach t in array array['campus_services','kitchen_chefs','food_items'] loop execute format('alter table %I enable row level security; grant all on %I to anon, authenticated; create policy "t see" on %I for select using (true)', t, t, t); end loop; end $$;
create policy "own" on campus_services for all using (auth.uid() = provider_id); create policy "Chefs manage own kitchen" on kitchen_chefs for all using (auth.uid() = user_id or is_admin());
create policy "Admins can update any chef" on kitchen_chefs for update to authenticated using (is_admin() or true) with check (is_admin() or true);
create policy "Chefs manage own food items" on food_items for all using (exists (select 1 from kitchen_chefs k where (k.id = food_items.kitchen_id or k.id = food_items.vendor_id) and k.user_id = auth.uid()) or is_admin());

-- A and B people, H verified host, M admin
create or replace function pg_temp.id(p text) returns text language sql as $$ select 'f1000000-0000-0000-0000-00000000000' || case p when 'A' then 'a' when 'B' then 'b' when 'H' then 'c' else 'd' end $$;
insert into auth.users (id, email) select pg_temp.id(p)::uuid, 's' || p || '@x.co' from unnest(array['A','B','H','M']) p;
set plaza.kyc_decision = 'f1000000-0000-0000-0000-00000000000c';
update profiles set full_name = 'Person ' || right(id::text, 1), role = case when id::text = pg_temp.id('M') then 'admin' when id::text = pg_temp.id('A') then 'student' else 'user' end, is_admin = id::text = pg_temp.id('M'), is_suspended = false, is_verified = id::text = pg_temp.id('H'), campus_id = 'fulafia' where id::text like 'f1000000-%';
alter table user_kyc disable trigger user; insert into user_kyc (user_id, status, kind) values (pg_temp.id('H')::uuid, 'verified', 'host'); alter table user_kyc enable trigger user;
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got = want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
create or replace function pg_temp.try(p text, q text) returns text language plpgsql as $$ declare n int; h text; m text; r text; begin
  perform set_config('request.jwt.claim.sub', coalesce(pg_temp.id(p), ''), false); if p = '' then perform set_config('request.jwt.claim.sub', '', false); set local role anon; else set local role authenticated; end if;
  if q ~* 'returning|^select' then execute q into r; else execute q; get diagnostics n = row_count; r := n; end if; reset role; perform set_config('request.jwt.claim.sub', '', false); return r;
  exception when others then get stacked diagnostics h = pg_exception_hint, m = message_text; reset role; perform set_config('request.jwt.claim.sub', '', false); return coalesce(nullif(h, ''), case when sqlstate = '42501' then 'refused' else 'no: ' || m end); end $$;
create function pg_temp.pic() returns text language sql as $$ select 'https://res.cloudinary.com/drjomxmbv/image/upload/v1/a.jpg' $$;
create function pg_temp.set(s text, what text default '') returns text language sql volatile as $$ -- what: status,see,post,approval,limit,fee
  select pg_temp.try('M', format('select set_section(''fulafia'', %L, %L, %L, %L, %L, %s, %s)', s, a[1], a[2], a[3], a[4], coalesce(nullif(a[5], ''), 'null'), coalesce(nullif(a[6], ''), 'null'))) from string_to_array(what, ',') a $$;
create function pg_temp.event(p text, st text default 'awaiting_payment', free boolean default true) returns text language sql volatile as $$ select pg_temp.try(p, format('insert into campus_events (organizer_id, title, venue, event_date, banner_url, is_free, regular_price, vip_price, status, campus_id) values (%L, ''Quiz night'', ''Hall'', now() + interval ''5 days'', '''', %L, %s, 0, %L, ''fulafia'') returning id || ''/'' || status', pg_temp.id(p), free, case when free then 0 else 500 end, st)) $$;
create function pg_temp.serv(p text, st text default 'awaiting_payment', phone text default '08031234567') returns text language sql volatile as $$ select pg_temp.try(p, format('insert into campus_services (provider_id, title, status, whatsapp, rating, is_provider_verified) values (%L, ''Hair cuts'', %L, %L, 5, true) returning id || ''/'' || status', pg_temp.id(p), st, phone)) $$;
create function pg_temp.lodge(p text) returns text language sql volatile as $$ select pg_temp.try(p, format('insert into listings (owner_id, title, rent_amount, photos, campus_id) values (%L, ''My lodge'', 90000, array[%L], ''fulafia'') returning status', pg_temp.id(p), pg_temp.pic())) $$;
create function pg_temp.item(p text) returns text language sql volatile as $$ select pg_temp.try(p, format('insert into marketplace_listings (seller_id, title, price, photos, campus_id) values (%L, ''Good fan'', 900, array[%L], ''fulafia'') returning status', pg_temp.id(p), pg_temp.pic())) $$;
create function pg_temp.room(p text) returns text language sql volatile as $$ select pg_temp.try(p, format('insert into roommate_requests (user_id, campus_id) values (%L, ''fulafia'') returning status', pg_temp.id(p))) $$;
insert into kitchen_chefs (id, name, whatsapp_number) values ('f1000000-0000-0000-0000-0000000000c1', 'Sample', '2348030000000'); insert into food_items (id, kitchen_id) values ('f1000000-0000-0000-0000-0000000000f1', 'f1000000-0000-0000-0000-0000000000c1');
select pg_temp.ok('before: anyone can change a kitchen''s number', pg_temp.try('A', 'update kitchen_chefs set whatsapp_number = ''666'' where name = ''Sample'''), '1');
insert into listings (id, owner_id, title, status, rent_amount, photos, campus_id) values ('f1000000-0000-0000-0000-0000000000a1', pg_temp.id('A')::uuid, 'Old lodge', 'archived', 5, array['x'], 'fulafia');

\i section_rules.sql
\i section_rules.sql

select pg_temp.ok('closed: nobody changes someone else''s kitchen', pg_temp.try('A', 'update kitchen_chefs set whatsapp_number = ''2348039999999'' where name = ''Sample'''), '0');
select pg_temp.ok('a kitchen without an owner waits for an admin', (select status from kitchen_chefs where name = 'Sample'), 'pending_approval');
select pg_temp.ok('every campus has six sections, a new one too', (select string_agg(distinct n::text, ',') from (select count(*) n from sections group by campus_id) x), '6');
insert into campuses (id, name, is_active) values ('newu', 'New U', false);
select pg_temp.ok('new campus', (select count(*)::text from sections where campus_id = 'newu'), '6');

select pg_temp.ok('market: everyone', pg_temp.item('A') || pg_temp.item('B'), 'activeactive');
select pg_temp.ok('roommates: everyone', pg_temp.room('B'), 'active');
select pg_temp.ok('housing: not for others', pg_temp.lodge('A'), 'need_hosts');
select pg_temp.ok('housing: verified hosts', pg_temp.lodge('H'), 'active');
select pg_temp.ok('housing: an archived lodge can''t come back without the check', pg_temp.try('A', 'update listings set status = ''active'' where id = ''f1000000-0000-0000-0000-0000000000a1'''), 'need_hosts');
select pg_temp.ok('housing: but can still be edited', pg_temp.try('A', 'update listings set description = ''x'' where id = ''f1000000-0000-0000-0000-0000000000a1'''), '1');

select pg_temp.ok('events and services: closed until there is a fee', pg_temp.event('A') || pg_temp.serv('A'), 'fee_not_setfee_not_set');
select pg_temp.ok('only an admin sets it', pg_temp.try('A', 'select set_section(''fulafia'', ''events'', ''on'', ''everyone'', ''everyone'', ''none'', null, 0)'), 'refused');
select pg_temp.ok('nobody writes settings directly', pg_temp.try('M', 'update sections set fee = 1') || pg_temp.try('A', 'insert into posting_fees values (''x'', gen_random_uuid(), ''events'', gen_random_uuid(), 1)') || pg_temp.try('A', format('insert into section_people values (%L, ''food'', ''allow'')', pg_temp.id('A'))), 'refusedrefusedrefused');
select pg_temp.set('events', 'on,everyone,everyone,none,,1000'), pg_temp.set('services', 'on,everyone,everyone,none,,700');
select pg_temp.ok('the change is in the log', (select count(*)::text from admin_audit_logs where action = 'Changed a section' and details like '%fee not set → 1000'), '1');
select pg_temp.ok('a free event has to pay too: older apps are told', pg_temp.event('A', 'active'), 'pay_to_post');
create temp table t as select split_part(pg_temp.event('A'), '/', 1)::uuid free, split_part(pg_temp.event('A', free => false), '/', 1)::uuid ticketed, split_part(pg_temp.serv('A'), '/', 1)::uuid service; grant select on t to authenticated, anon;
select pg_temp.ok('unpaid posts wait, and only their owner sees them', (select string_agg(distinct status, ',') from campus_events where id in (select free from t union select ticketed from t)) || pg_temp.try('B', 'select count(*) from campus_services where id = (select service from t)') || pg_temp.try('A', 'select count(*) from campus_services where id = (select service from t)'), 'awaiting_payment01');
select pg_temp.ok('nobody skips the payment', pg_temp.try('A', 'update campus_events set status = ''active'' where id = (select free from t) returning status') || '/' || pg_temp.try('A', 'update campus_services set status = ''active'' where id = (select service from t) returning status') || '/' || pg_temp.try('A', 'update campus_events set status = ''cancelled'' where id = (select free from t) returning status'), 'awaiting_payment/awaiting_payment/awaiting_payment');
select pg_temp.ok('people can''t call the payment functions', pg_temp.try('A', 'select confirm_posting_fee(''r1'', 1000)') || pg_temp.try('A', format('select start_posting_fee(%L, ''events'', (select free from t), ''r0'')', pg_temp.id('A'))), 'refusedrefused');
select pg_temp.ok('the price comes from the settings', (select amount || title from start_posting_fee(pg_temp.id('A')::uuid, 'events', (select free from t), 'r1')), '1000Quiz night');
do $$ begin perform start_posting_fee(pg_temp.id('B')::uuid, 'events', (select free from t), 'r2'); raise notice 'x'; exception when raise_exception then create temp table refused_b as select 1; end $$;
select pg_temp.ok('not for someone else''s post', (select count(*)::text from refused_b), '1');
select pg_temp.set('events', 'on,everyone,everyone,none,,5000');
select pg_temp.ok('too little money does nothing', confirm_posting_fee('r1', 999) || (select status from campus_events where id = (select free from t)), 'shortawaiting_payment');
select pg_temp.ok('paid at the price they saw: live', confirm_posting_fee('r1', 1000), 'active');
select pg_temp.ok('and the event says so', (select status from campus_events where id = (select free from t)), 'active');
select pg_temp.ok('a second call changes nothing', confirm_posting_fee('r1', 1000), 'paid');
select pg_temp.ok('they are told once', (select count(*)::text from notifications where user_id = pg_temp.id('A')::uuid and title = 'Your post is live'), '1');
select pg_temp.ok('an unknown reference does nothing', confirm_posting_fee('zzz', 1000), 'unknown');
select start_posting_fee(pg_temp.id('A')::uuid, 'events', (select ticketed from t), 'r3'), start_posting_fee(pg_temp.id('A')::uuid, 'events', (select ticketed from t), 'r4');
select pg_temp.ok('selling tickets: paid, then an admin checks', confirm_posting_fee('r3', 5000), 'pending_approval');
select pg_temp.ok('paid twice: kept for a refund', confirm_posting_fee('r4', 5000), 'extra');
select pg_temp.ok('and marked', (select status from posting_fees where reference = 'r4'), 'extra');
select start_posting_fee(pg_temp.id('A')::uuid, 'services', (select service from t), 'r5');
select pg_temp.ok('a paid service is live, with nothing invented', confirm_posting_fee('r5', 700) || (select '/' || rating || '/' || is_provider_verified || '/' || provider_name from campus_services where id = (select service from t)), 'active/0/false/Person a');
select pg_temp.ok('everyone sees it', pg_temp.try('', 'select count(*) from campus_services where id = (select service from t)'), '1');
select pg_temp.ok('a service needs a number', pg_temp.serv('A', phone => ''), 'post_phone');

create function pg_temp.kitchen(p text, extra text default '') returns text language sql volatile as $$ select pg_temp.try(p, format('insert into kitchen_chefs (user_id, name, whatsapp_number, rating, status) values (%L, ''Mama Ada'', ''08031234567'', 5, ''active'') returning status || ''/'' || rating', pg_temp.id(p))) $$;
select pg_temp.ok('kitchens can register before food opens, and wait', pg_temp.kitchen('A'), 'pending_approval/0');
select pg_temp.ok('one kitchen each', pg_temp.kitchen('A'), 'kitchen_exists');
select pg_temp.ok('nobody approves their own', pg_temp.try('A', 'update kitchen_chefs set status = ''active'', rating = 5 where name = ''Mama Ada'' returning status || rating'), 'pending_approval0');
select pg_temp.ok('its menu can be prepared', pg_temp.try('A', 'insert into food_items (kitchen_id, name, price) select id, ''Jollof'', 1500 from kitchen_chefs where name = ''Mama Ada'' returning kitchen_name'), 'Mama Ada');
select pg_temp.ok('no dishes in someone else''s kitchen', pg_temp.try('A', 'insert into food_items (kitchen_id, vendor_id, name) select ''f1000000-0000-0000-0000-0000000000c1'', id, ''Bad'' from kitchen_chefs where name = ''Mama Ada'''), 'refused');
select pg_temp.set('food', 'on,everyone,everyone,none,,');
select pg_temp.ok('food always needs approval', (select approval from sections where campus_id = 'fulafia' and section = 'food'), 'every');
select pg_temp.ok('waiting kitchens and dishes are hidden', pg_temp.try('B', 'select count(*) from kitchen_chefs') || pg_temp.try('B', 'select count(*) from food_items'), '00');
select pg_temp.ok('admins see what waits, others don''t', pg_temp.try('M', 'select string_agg(section, '','' order by section) from waiting_posts(''fulafia'') where owner_id::text like ''f10%''') || pg_temp.try('A', 'select count(*) from waiting_posts(null)'), 'events,foodrefused');
select pg_temp.ok('the fee shows next to a waiting event', pg_temp.try('M', 'select fee_paid from waiting_posts(null) where id = (select ticketed from t)'), '5000');
create temp table k as select id from kitchen_chefs where name = 'Mama Ada'; grant select on k to authenticated;
select pg_temp.ok('only admins decide', pg_temp.try('A', 'select review_post(''food'', (select id from k), true)'), 'refused');
select pg_temp.ok('a refusal needs a reason', pg_temp.try('M', 'select review_post(''food'', (select id from k), false)'), 'no: Say why, so they know what to change.');
select pg_temp.try('M', 'select review_post(''food'', (select id from k), false, ''Add a clear address'')');
select pg_temp.ok('refused, and told why', (select status from kitchen_chefs where id = (select id from k)) || (select count(*) from notifications where body like '%Add a clear address'), 'rejected1');
select pg_temp.ok('changing it asks again', pg_temp.try('A', 'update kitchen_chefs set bio = ''12 Gate road'' where name = ''Mama Ada'' returning status'), 'pending_approval');
select pg_temp.try('M', 'select review_post(''food'', (select id from k), true)');
select pg_temp.ok('approved: people see the kitchen and the menu', pg_temp.try('B', 'select count(*) from kitchen_chefs') || pg_temp.try('', 'select count(*) from food_items'), '11');
select pg_temp.ok('an approved kitchen stays approved when it opens and closes', pg_temp.try('A', 'update kitchen_chefs set is_open = false where name = ''Mama Ada'' returning status'), 'active');

select pg_temp.set('market', 'off,everyone,everyone,none,,');
select pg_temp.ok('off: hidden and closed, the seller still sees their own', pg_temp.try('H', 'select count(*) from marketplace_listings where title = ''Good fan''') || pg_temp.item('B') || pg_temp.try('A', 'select count(*) from marketplace_listings where title = ''Good fan'''), '0section_off1');
select pg_temp.set('market', 'soon,everyone,everyone,none,,');
select pg_temp.ok('soon: the apps are told', pg_temp.try('B', 'select status || can_see || can_post || hint from my_sections(''fulafia'') where section = ''market'''), 'soonfalsefalsesection_soon');
select pg_temp.set('market', 'testers,everyone,everyone,none,,');
select pg_temp.try('M', format('select set_section_person(%L, ''market'', ''allow'')', pg_temp.id('B')));
select pg_temp.ok('testers: only chosen people', pg_temp.item('B') || pg_temp.item('A') || pg_temp.try('H', 'select count(*) from marketplace_listings where title = ''Good fan'''), 'activesection_soon0');
select pg_temp.set('market', 'on,signed_in,everyone,first,2,');
select pg_temp.ok('signed-in only', pg_temp.try('', 'select count(*) from marketplace_listings where title = ''Good fan''') || pg_temp.try('H', 'select can_see from my_sections(''fulafia'') where section = ''market'''), '0true');
select pg_temp.ok('first post waits, and can''t be switched on', pg_temp.item('H') || pg_temp.try('H', format('update marketplace_listings set status = ''active'' where seller_id = %L returning status', pg_temp.id('H'))), 'pending_approvalpending_approval');
select pg_temp.ok('daily limit', pg_temp.item('B'), 'post_limit');
select pg_temp.set('market', 'on,everyone,everyone,none,,'), pg_temp.try('M', format('select set_section_person(%L, ''market'', ''block'')', pg_temp.id('B')));
select pg_temp.ok('one person blocked in one section', pg_temp.item('B') || pg_temp.item('A') || pg_temp.room('B'), 'section_blockedactiveactive');
select pg_temp.set('market', 'on,students,students,none,,');
select pg_temp.ok('students only', pg_temp.try('A', 'select can_see from my_sections(''fulafia'') where section = ''market''') || pg_temp.item('H') || pg_temp.try('H', 'select can_see from my_sections(''fulafia'') where section = ''market'''), 'trueneed_studentsfalse');
select pg_temp.ok('admins post anywhere', pg_temp.item('M'), 'active');
select pg_temp.ok('settings survive a second run', (select who_post from sections where campus_id = 'fulafia' and section = 'market'), 'students');
