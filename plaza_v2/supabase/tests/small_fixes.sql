alter table public.campus_waitlist enable row level security;
create policy "Allow anon and auth read on campus_waitlist" on public.campus_waitlist for select to anon, authenticated using (true);
create policy "Allow public insert into campus_waitlist" on public.campus_waitlist for insert to anon, authenticated with check (true);
grant select, insert on public.campus_waitlist to anon, authenticated;
grant all on public.platform_secrets to anon, authenticated;
alter table public.profiles add column if not exists updated_at timestamptz;
alter table auth.users add column if not exists created_at timestamptz default now();
alter table auth.users disable trigger user;
insert into auth.users (id, email, raw_user_meta_data) values ('e0000000-0000-0000-0000-000000000001','lost@x.co','{"full_name":"Lost One"}');
alter table auth.users enable trigger user;
create temp table before as select count(*) n, md5(string_agg(p::text, '' order by id)) h from public.profiles p;
\i small_fixes.sql
\i small_fixes.sql
select case when (select full_name = 'Lost One' and campus_id = 'fulafia' and not is_verified and not is_admin from profiles where id = 'e0000000-0000-0000-0000-000000000001') then 'ok   ' else 'FAIL ' end || 'account without a profile gets a normal one';
select case when md5(string_agg(p::text, '' order by id)) = (select h from before) then 'ok   ' else 'FAIL ' end || 'existing profiles unchanged' from public.profiles p where id <> 'e0000000-0000-0000-0000-000000000001';
select case when not has_table_privilege('anon','public.platform_secrets','select') and not has_table_privilege('authenticated','public.platform_secrets','select') then 'ok   ' else 'FAIL ' end || 'key table closed to visitors and users';
set role anon;
select case when count(*) = 0 then 'ok   ' else 'FAIL ' end || 'visitors cannot read the waitlist' from campus_waitlist;
insert into campus_waitlist (full_name) values ('New Person');
select 'ok   visitors can still join the waitlist';
reset role;
select set_config('request.jwt.claim.sub','d0000000-0000-0000-0000-000000000001',false) \g /dev/null
set role authenticated;
select case when public.is_admin() and count(*) >= 3 then 'ok   ' else 'FAIL ' end || 'admins can read the waitlist' from campus_waitlist;
reset role;
