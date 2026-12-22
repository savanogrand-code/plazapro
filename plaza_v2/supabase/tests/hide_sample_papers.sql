create table if not exists public.academic_materials (id uuid primary key default gen_random_uuid(), course_code text, file_url text, uploader_id uuid);
alter table public.academic_materials enable row level security;
create policy "Academic materials viewable by everyone" on public.academic_materials for select using (true);
create policy "Admins can manage materials." on public.academic_materials for all using (public.is_admin());
create policy "Authenticated users can upload materials." on public.academic_materials for insert with check (auth.uid() is not null);
create policy "Uploaders and admins update materials" on public.academic_materials for update using (auth.uid() = uploader_id or public.is_admin());
grant all on public.academic_materials to anon, authenticated;
insert into public.academic_materials (id, course_code, file_url)
select ('a1111111-000' || i || '-4000-8000-00000000000' || i)::uuid, 'S' || i,
       case when i < 7 then 'https://images.unsplash.com/x' when i = 7 then 'https://uroekdmwwuqfllalhbma.supabase.co/x' else 'https://api.plazapro.shop/real.pdf' end
  from generate_series(1, 8) i;
insert into public.academic_materials (course_code, file_url) values ('MCB 412', 'https://uroekdmwwuqfllalhbma.supabase.co/y');
\i hide_sample_papers.sql
create temp table t as select id, hidden_at from academic_materials;
\i hide_sample_papers.sql
select case when (select count(*) from academic_materials where hidden_at is not null) = 7 and (select count(*) from academic_materials) = 9 then 'ok   ' else 'FAIL ' end || 'samples hidden, nothing deleted';
select case when not exists (select 1 from t join academic_materials m using (id) where t.hidden_at is distinct from m.hidden_at) then 'ok   ' else 'FAIL ' end || 'a second run changes nothing';
select set_config('request.jwt.claim.sub','',false) \g /dev/null
set role anon;
select case when string_agg(course_code, ',' order by course_code) = 'MCB 412,S8' then 'ok   ' else 'FAIL ' end || 'visitors see only the real and replaced papers' from academic_materials;
reset role;
select set_config('request.jwt.claim.sub','d0000000-0000-0000-0000-000000000001',false) \g /dev/null
set role authenticated;
select case when public.is_admin() and count(*) = 2 then 'ok   ' else 'FAIL ' end || 'admins see the same' from academic_materials;
insert into academic_materials (course_code, file_url, uploader_id) values ('NEW 101', 'https://api.plazapro.shop/n.pdf', auth.uid()) returning 'ok   new papers can be added and read back';
update academic_materials set course_code = 'NEW 102' where course_code = 'NEW 101' returning 'ok   new papers can be edited';
reset role;
update academic_materials set hidden_at = null where id::text like 'a1111111-%';
set role anon;
select case when count(*) = 10 then 'ok   ' else 'FAIL ' end || 'undo brings them back' from academic_materials;
reset role;
