create table public.offers (id uuid primary key default gen_random_uuid(), conversation_id uuid not null, listing_id uuid not null, listing_type text not null default 'marketplace', buyer_id uuid not null, seller_id uuid not null,
  amount numeric not null, counter_amount numeric, status text not null default 'pending', seller_confirmed_at timestamptz, buyer_confirmed_at timestamptz, created_at timestamptz not null default now(), updated_at timestamptz not null default now(), offer_amount numeric, handover_code text);
create table public.reviews (id uuid primary key default gen_random_uuid(), deal_id uuid references offers(id) on delete set null, listing_id uuid, listing_type text default 'marketplace', reviewer_id uuid not null, reviewee_id uuid not null, rating int not null check (rating between 1 and 5), comment text, created_at timestamptz default now(), target_user_id uuid);
create function sync_review() returns trigger language plpgsql as $$ begin new.target_user_id := coalesce(new.target_user_id, new.reviewee_id); return new; end $$;
create trigger trg_sync_review_columns before insert on reviews for each row execute function sync_review();
create function sync_offer() returns trigger language plpgsql as $$ begin new.offer_amount := coalesce(new.offer_amount, new.amount); new.amount := coalesce(new.amount, new.offer_amount); return new; end $$;
create trigger trg_sync_offer_columns before insert or update on offers for each row execute function sync_offer();
alter table offers enable row level security; alter table reviews enable row level security;
grant all on offers, reviews to anon, authenticated;
create policy "Buyers create offers" on offers for insert with check (auth.uid() = buyer_id);
create policy "Participants update offers" on offers for update using (auth.uid() in (buyer_id, seller_id));
create policy "Participants view offers" on offers for select using (auth.uid() in (buyer_id, seller_id));
create policy "Reviews viewable by public" on reviews for select using (true);
create policy "Authenticated users can create reviews" on reviews for insert with check (auth.uid() = reviewer_id);
create policy "Students insert reviews" on reviews for insert with check (auth.uid() = reviewer_id);
create policy "Users can insert their own reviews." on reviews for insert with check (auth.uid() = reviewer_id);

-- B buys from S in their chat; X is someone else
insert into auth.users (id, email) values ('fb000000-0000-0000-0000-00000000000b','rb@x.co'),('fb000000-0000-0000-0000-00000000000c','rs@x.co'),('fb000000-0000-0000-0000-00000000000d','rx@x.co');
insert into conversations (id, participant_1, participant_2) values ('fb000000-0000-0000-0000-0000000000c1','fb000000-0000-0000-0000-00000000000b','fb000000-0000-0000-0000-00000000000c');
insert into marketplace_listings (id, seller_id, title) values ('fb000000-0000-0000-0000-0000000000e1','fb000000-0000-0000-0000-00000000000c','Fan');
create function pg_temp.try(p text, q text) returns text language plpgsql as $$ declare n int; begin
  perform set_config('request.jwt.claim.sub', 'fb000000-0000-0000-0000-00000000000' || case p when 'B' then 'b' when 'S' then 'c' else 'd' end, false); set local role authenticated;
  execute q; get diagnostics n = row_count; reset role; return n::text;
  exception when insufficient_privilege then reset role; return 'refused'; when unique_violation then reset role; return 'duplicate'; end $$;
create function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got = want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
-- offer(id digit, status, extra column, extra value)
create function pg_temp.offer(n text, st text default 'pending', amt text default '5000', sel text default 'c', extra text default '', val text default '') returns text language sql as $$
  select format('insert into offers (id, conversation_id, listing_id, buyer_id, seller_id, status, amount%s) values (%L,%L,%L,%L,%L,%L,%L%s)', extra, 'fb000000-0000-0000-0000-0000000000f' || n, 'fb000000-0000-0000-0000-0000000000c1',
    'fb000000-0000-0000-0000-0000000000e1', 'fb000000-0000-0000-0000-00000000000b', 'fb000000-0000-0000-0000-00000000000' || sel, st, amt, val) $$;
create function pg_temp.up(n text, s text) returns text language sql as $$ select format('update offers set %s where id = %L', s, 'fb000000-0000-0000-0000-0000000000f' || n) $$;
create function pg_temp.review(n text, r text, e text, extra text default '', val text default '') returns text language sql as $$
  select format('insert into reviews (deal_id, listing_id, listing_type, rating, reviewer_id, reviewee_id%s) values (%s, %L, %L, 5, %L, %L%s)', extra, case when n = '' then 'null' else quote_literal('fb000000-0000-0000-0000-0000000000f' || n) end,
    'fb000000-0000-0000-0000-0000000000e1', 'marketplace', 'fb000000-0000-0000-0000-00000000000' || r, 'fb000000-0000-0000-0000-00000000000' || e, val) $$;

select pg_temp.ok('before: a stranger can review anyone', pg_temp.try('X', pg_temp.review('', 'd', 'c')), '1');
select pg_temp.ok('before: a buyer can invent a completed deal', pg_temp.try('B', pg_temp.offer('0', 'completed')), '1');
delete from offers;
\i reviews_real_deals.sql
\i reviews_real_deals.sql
select pg_temp.ok('a review with no deal is refused', pg_temp.try('X', pg_temp.review('', 'd', 'c')), 'refused');
select pg_temp.ok('an offer can''t start as completed', pg_temp.try('B', pg_temp.offer('1', 'completed')), 'refused');
select pg_temp.ok('or already confirmed', pg_temp.try('B', pg_temp.offer('1', 'pending', '5000', 'c', ', seller_confirmed_at', ', now()')), 'refused');
select pg_temp.ok('an offer to someone who isn''t the seller is refused', pg_temp.try('B', pg_temp.offer('1', 'pending', '5000', 'd')), 'refused');
select pg_temp.ok('a zero amount is refused', pg_temp.try('B', pg_temp.offer('1', 'pending', '0')), 'refused');
select pg_temp.ok('"NaN" is refused', pg_temp.try('B', pg_temp.offer('1', 'pending', 'NaN')), 'refused');
select pg_temp.ok('an offer with only offer_amount -5 is refused', pg_temp.try('B', replace(pg_temp.offer('1', 'pending', '-5'), ', amount)', ', offer_amount)')), 'refused');
select pg_temp.ok('an offer with only offer_amount NaN is refused', pg_temp.try('B', replace(pg_temp.offer('1', 'pending', 'NaN'), ', amount)', ', offer_amount)')), 'refused');
select pg_temp.ok('an offer with only offer_amount 1e15 is refused', pg_temp.try('B', replace(pg_temp.offer('1', 'pending', '1e15'), ', amount)', ', offer_amount)')), 'refused');
select pg_temp.ok('a normal offer works', pg_temp.try('B', pg_temp.offer('1')), '1');
select pg_temp.ok('no review before the deal is done', pg_temp.try('B', pg_temp.review('1', 'b', 'c')), 'refused');
select pg_temp.ok('the buyer can''t accept their own offer', pg_temp.try('B', pg_temp.up('1', 'status = ''accepted''')), 'refused');
select pg_temp.ok('nobody can jump to completed', pg_temp.try('S', pg_temp.up('1', 'status = ''completed''')), 'refused');
select pg_temp.ok('no confirming before it''s accepted', pg_temp.try('B', pg_temp.up('1', 'status = ''buyer_confirmed'', buyer_confirmed_at = now()')), 'refused');
select pg_temp.ok('the seller accepts', pg_temp.try('S', pg_temp.up('1', 'status = ''accepted'', handover_code = ''1234'', updated_at = now()')), '1');
select pg_temp.ok('the price can''t be changed afterwards', pg_temp.try('B', pg_temp.up('1', 'amount = 1')), 'refused');
select pg_temp.ok('the deal can''t be moved to another person', pg_temp.try('B', pg_temp.up('1', 'seller_id = ''fb000000-0000-0000-0000-00000000000d''')), 'refused');
select pg_temp.ok('the buyer can''t confirm for the seller', pg_temp.try('B', pg_temp.up('1', 'status = ''completed'', seller_confirmed_at = now(), buyer_confirmed_at = now()')), 'refused');
select pg_temp.ok('the seller confirms', pg_temp.try('S', pg_temp.up('1', 'status = ''seller_confirmed'', seller_confirmed_at = ''2020-01-01''')), '1');
select pg_temp.ok('the time comes from the server', (select (seller_confirmed_at > '2025-01-01')::text from offers), 'true');
select pg_temp.ok('no review with only one side confirmed', pg_temp.try('S', pg_temp.review('1', 'c', 'b')), 'refused');
select pg_temp.ok('the buyer confirms', pg_temp.try('B', pg_temp.up('1', 'status = ''buyer_confirmed'', buyer_confirmed_at = now()')), '1');
select pg_temp.ok('both confirmed completes it, even at the same moment', (select status from offers), 'completed');
select pg_temp.ok('a completed deal can''t be undone', pg_temp.try('S', pg_temp.up('1', 'status = ''declined''')), 'refused');
select pg_temp.ok('an outsider can''t use the deal', pg_temp.try('X', pg_temp.review('1', 'd', 'c')), 'refused');
select pg_temp.ok('the buyer can''t review someone else with it', pg_temp.try('B', pg_temp.review('1', 'b', 'd')), 'refused');
select pg_temp.ok('or sneak in another person as the target', pg_temp.try('B', pg_temp.review('1', 'b', 'c', ', target_user_id', ', ''fb000000-0000-0000-0000-00000000000d''')), 'refused');
select pg_temp.ok('or review themselves', pg_temp.try('B', pg_temp.review('1', 'b', 'b')), 'refused');
select pg_temp.ok('the buyer reviews the seller', pg_temp.try('B', pg_temp.review('1', 'b', 'c')), '1');
select pg_temp.ok('only once', pg_temp.try('B', pg_temp.review('1', 'b', 'c')), 'duplicate');
select pg_temp.ok('the seller reviews the buyer', pg_temp.try('S', pg_temp.review('1', 'c', 'b')), '1');
select pg_temp.ok('another offer', pg_temp.try('B', pg_temp.offer('2')), '1');
select pg_temp.ok('the buyer can''t set a counter price', pg_temp.try('B', pg_temp.up('2', 'status = ''countered'', counter_amount = 1')), 'refused');
select pg_temp.ok('the seller counters', pg_temp.try('S', pg_temp.up('2', 'status = ''countered'', counter_amount = 6000')), '1');
select pg_temp.ok('the buyer accepts the counter', pg_temp.try('B', pg_temp.up('2', 'status = ''accepted''')), '1');
select pg_temp.ok('older reviews are kept', (select count(*)::text from reviews where deal_id is null), '1');
create policy "surprise" on reviews for insert with check (true);
\set ON_ERROR_STOP off
begin;
\i reviews_real_deals.sql
rollback;
select pg_temp.ok('an unknown open rule stops the script', (select count(*)::text from pg_policies where policyname = 'surprise' and tablename = 'reviews'), '1');
drop policy "surprise" on reviews;
