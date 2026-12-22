create function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got = want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
begin;
delete from offers;
select pg_temp.ok('before: deleting a deal empties its reviews', (select count(*)::text from reviews where deal_id is not null), '0');
rollback;
\i keep_reviews.sql
\i keep_reviews.sql
delete from offers;
select pg_temp.ok('reviews keep their deal after it''s deleted', (select count(*)::text from reviews where deal_id is not null), '2');
select set_config('request.jwt.claim.sub', 'fb000000-0000-0000-0000-00000000000b', false) \g /dev/null
set role authenticated;
\set ON_ERROR_STOP off
insert into reviews (deal_id, listing_type, rating, reviewer_id, reviewee_id) values ('fb000000-0000-0000-0000-0000000000f7', 'marketplace', 1, 'fb000000-0000-0000-0000-00000000000b', 'fb000000-0000-0000-0000-00000000000c');
reset role;
select pg_temp.ok('a made-up deal is still refused', (select count(*)::text from reviews where deal_id = 'fb000000-0000-0000-0000-0000000000f7'), '0');
