-- Behaviour of multi_campus.sql. Every check prints ok or FAIL.
\set QUIET on
\pset tuples_only on
\pset format unaligned
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();
create trigger trg_waitlist after insert on campus_waitlist for each row execute function public.notify_waitlist_pioneer_email();
create function pg_temp.ok(name text, pass boolean) returns text language sql as $$ select case when pass then 'ok   ' else 'FAIL ' end || name $$;
create function pg_temp.fails(cmd text) returns boolean language plpgsql as $$ begin execute cmd; return false; exception when raise_exception then return sqlerrm like '%not open%'; end $$;
grant usage on schema public to authenticated;

select pg_temp.ok('fulafia open, unused campuses closed', (select string_agg(id, ',') from campuses where is_active) = 'fulafia');
insert into auth.users (id, email, raw_user_meta_data) values
 ('d0000000-0000-0000-0000-000000000001','a@x.co','{}'),
 ('d0000000-0000-0000-0000-000000000002','b@x.co','{"campus_id":"unilag"}'),
 ('d0000000-0000-0000-0000-000000000003','c@x.co','{"campus_id":"nonsense"}');
select pg_temp.ok('no, closed and unknown campus all sign up on fulafia', (select count(*) from profiles where id::text like 'd0000000%' and campus_id = 'fulafia') = 3);

update campuses set is_active = true where id = 'unilag';
insert into auth.users (id, email, raw_user_meta_data) values ('d0000000-0000-0000-0000-000000000004','d@x.co','{"campus_id":"unilag","full_name":"Ada"}');
select pg_temp.ok('open campus is used at sign-up', (select campus_id || full_name || role from profiles where id = 'd0000000-0000-0000-0000-000000000004') = 'unilagAda' || 'user');

select set_config('request.jwt.claim.sub','d0000000-0000-0000-0000-000000000001', false), set_config('request.jwt.claim.role','authenticated', false) \g /dev/null
set role authenticated;
update profiles set campus_id = 'unilag' where id = 'd0000000-0000-0000-0000-000000000001';
select pg_temp.ok('person can move to an open campus', (select campus_id from profiles where id = 'd0000000-0000-0000-0000-000000000001') = 'unilag');
select pg_temp.ok('person cannot move to a closed campus', pg_temp.fails($$update profiles set campus_id = 'abu' where id = 'd0000000-0000-0000-0000-000000000001'$$));
reset role;
select pg_temp.ok('cannot post an item to a closed campus', pg_temp.fails($$insert into marketplace_listings (title, campus_id) values ('x','abu')$$));
select pg_temp.ok('cannot post a lodge to a closed campus', pg_temp.fails($$insert into listings (title, campus_id) values ('x','abu')$$));
select pg_temp.ok('cannot post a roommate request to a closed campus', pg_temp.fails($$insert into roommate_requests (campus_id) values ('abu')$$));
select pg_temp.ok('cannot post an event to a closed campus', pg_temp.fails($$insert into campus_events (title, campus_id) values ('x','abu')$$));
insert into listings (id, title, campus_id) values ('e0000000-0000-0000-0000-000000000001','Lodge','unilag'), ('e0000000-0000-0000-0000-000000000002','Lodge', null);
select pg_temp.ok('can post to an open campus; empty means fulafia', (select string_agg(campus_id, ',' order by id) from listings where id::text like 'e0000000%') = 'unilag,fulafia');
update campuses set is_active = false where id = 'unilag';
update listings set title = 'New title' where id = 'e0000000-0000-0000-0000-000000000001';
update profiles set full_name = 'Still Here' where id = 'd0000000-0000-0000-0000-000000000004';
select pg_temp.ok('editing still works after a campus closes', (select title from listings where id = 'e0000000-0000-0000-0000-000000000001') = 'New title' and (select full_name from profiles where id = 'd0000000-0000-0000-0000-000000000004') = 'Still Here');
set role authenticated;
update campuses set is_active = true where id = 'abu';
reset role;
select pg_temp.ok('ordinary person cannot open a campus', not (select is_active from campuses where id = 'abu'));
update profiles set is_admin = true where id = 'd0000000-0000-0000-0000-000000000001';
insert into marketplace_listings (title, campus_id) values ('prepared by staff','abu');
select pg_temp.ok('staff can prepare a closed campus', (select count(*) from marketplace_listings where campus_id = 'abu') = 1);

update platform_secrets set value = repeat('k', 40) where key = 'service_role_key';
truncate net.calls;
insert into campus_waitlist (full_name, metadata) values ('Ada','{"email":"ada@x.co"}'), ('No Mail','{}');
select pg_temp.ok('waitlist email goes to this server, once', (select count(*) from net.calls) = 1 and (select url from net.calls) like 'https://api.plazapro.shop/%');

-- Running the file again must not close a campus an admin opened.
update campuses set is_active = true where id in ('abu','unilag');
insert into campuses (id, name) values ('ui','University of Ibadan');
