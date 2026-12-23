drop policy if exists "surprise" on storage.objects; -- left by the create_rules check
alter table storage.buckets add column if not exists name text; grant delete on storage.objects to authenticated;
alter table academic_materials add column if not exists is_verified boolean not null default false, add column if not exists uploader_role text,
  add column if not exists download_count int not null default 0, add column if not exists upvote_count int not null default 0;
grant select, delete on storage.objects to authenticated;
delete from academic_materials;
create function pg_temp.t(ok boolean, name text) returns text language sql as $$ select case when ok then 'ok   ' else 'FAIL ' end || name $$;
grant execute on function pg_temp.t(boolean, text) to public;
insert into academic_materials (course_code, file_url, hidden_at) values ('OLD 1', 'a', null), ('SAMPLE 1', 'b', now());
insert into profiles (id, role) values ('d0000000-0000-0000-0000-000000000001', 'admin') on conflict (id) do update set role = 'admin';
\i paper_approval.sql
select pg_temp.t((select is_verified from academic_materials where course_code = 'OLD 1') and not (select is_verified from academic_materials where course_code = 'SAMPLE 1'), 'papers already showing stay, samples stay unapproved');
create temp table who as select (select id from profiles where not coalesce(role in ('admin','super_admin'), false) order by id limit 1) a,
  (select id from profiles where not coalesce(role in ('admin','super_admin'), false) order by id offset 1 limit 1) b, 'd0000000-0000-0000-0000-000000000001'::uuid adm;
grant select on who to public;
select set_config('request.jwt.claim.sub', a::text, false) from who \g /dev/null
set role authenticated;
insert into academic_materials (course_code, file_url, uploader_id, uploader_role, is_verified, download_count) select 'NEW 1', 'c', a, 'Admin', true, 900 from who;
select pg_temp.t(count(*) = 1 and bool_and(not is_verified and uploader_role <> 'Admin' and download_count = 0), 'a student''s paper waits, whatever the app claims; they still see it') from academic_materials where course_code = 'NEW 1';
insert into academic_materials (course_code, file_url, uploader_id) select 'NEW 2', 'c', a from who;
update academic_materials set is_verified = true where course_code = 'NEW 1';
select pg_temp.t(not is_verified, 'they can''t approve their own') from academic_materials where course_code = 'NEW 1';
select pg_temp.t(count(*) = 0, 'and can''t open original photos') from storage.objects where bucket_id = 'paper-photos';
reset role;
insert into storage.objects (bucket_id, name) values ('paper-photos', 'abc/1.jpg');
set role authenticated;
select pg_temp.t(count(*) = 0, 'still can''t with a photo there') from storage.objects where bucket_id = 'paper-photos';
do $$ begin
  insert into storage.objects (bucket_id, name) values ('paper-photos', 'x/1.jpg');
  raise exception 'FAIL a student added an original photo';
exception when insufficient_privilege then raise info 'ok   students can''t add files there'; end $$;
reset role;
select set_config('request.jwt.claim.sub', b::text, false) from who \g /dev/null
set role authenticated;
select pg_temp.t(string_agg(course_code, ',') = 'OLD 1', 'other students see only approved papers') from academic_materials;
insert into academic_materials (course_code, file_url, uploader_id) values ('NEW 3', 'c', auth.uid());
reset role;
select set_config('request.jwt.claim.sub', '', false) \g /dev/null
set role anon;
select pg_temp.t(string_agg(course_code, ',') = 'OLD 1', 'visitors too') from academic_materials;
reset role;
select set_config('request.jwt.claim.sub', adm::text, false) from who \g /dev/null
set role authenticated;
select pg_temp.t(count(*) = 4, 'admins see the waiting ones') from academic_materials;
select pg_temp.t(count(*) = 1, 'admins open original photos') from storage.objects where bucket_id = 'paper-photos';
update academic_materials set is_verified = true where course_code = 'NEW 1';
insert into academic_materials (course_code, file_url, is_verified) values ('ADM 1', 'z', true);
reset role;
select set_config('request.jwt.claim.sub', b::text, false) from who \g /dev/null
set role authenticated;
select pg_temp.t(count(*) = 4, 'approved and admin papers show at once') from academic_materials;
reset role;
select set_config('request.jwt.claim.sub', a::text, false) from who \g /dev/null
update academic_materials set download_count = download_count + 1 where course_code = 'NEW 1';
select pg_temp.t(is_verified and download_count = 1, 'a download doesn''t undo approval') from academic_materials where course_code = 'NEW 1';
set role authenticated;
update academic_materials set file_url = 'swapped' where course_code = 'NEW 1';
select pg_temp.t(not is_verified, 'swapping the file after approval sends it back') from academic_materials where course_code = 'NEW 1';
reset role;
select set_config('request.jwt.claim.sub', '', false) \g /dev/null
\i paper_approval.sql
select pg_temp.t(count(*) = 3, 'a second run approves nothing') from academic_materials where not is_verified and hidden_at is null;
