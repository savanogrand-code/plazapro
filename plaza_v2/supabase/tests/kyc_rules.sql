-- The live columns, rules and triggers this file works on
alter table user_kyc add column nin_url text, add column student_id_url text, add column selfie_with_id_url text, add column property_doc_url text, add column matric_number text,
  add column submitted_at timestamptz not null default now(), add column reviewed_at timestamptz, add column reviewed_by uuid, add column created_at timestamptz default now(), add column updated_at timestamptz default now();
alter table listings add column if not exists is_verified boolean default false;
create table if not exists admin_audit_logs (id uuid primary key default gen_random_uuid(), admin_id uuid, admin_name text, action text, target text, category text, created_at timestamptz, details text, target_user_id uuid);
create table user_achievements (user_id uuid, badge_id text); alter table user_achievements enable row level security;
create policy "own" on user_achievements for insert with check (auth.uid() = user_id);
create table storage.buckets (id text primary key, public boolean, file_size_limit bigint, allowed_mime_types text[]); insert into storage.buckets values ('verification-docs', false);
create or replace function public.is_admin() returns boolean language sql stable security definer set search_path = public as $$ select exists (select 1 from profiles where id = auth.uid() and role in ('admin','super_admin')) $$;
create function admin_set_kyc_status(target_user_id uuid, new_status text, reason text default null) returns void language sql as $$ select $$;
do $$ declare p record; begin for p in select policyname from pg_policies where schemaname = 'public' and tablename = 'user_kyc' loop execute format('drop policy %I on user_kyc', p.policyname); end loop; end $$;
create policy "Users view own KYC" on user_kyc for select using (auth.uid() = user_id);
create policy "Admins view all KYC" on user_kyc for select using (is_admin());
create policy "Admins update KYC status" on user_kyc for update using (is_admin());
create policy "Users submit own KYC" on user_kyc for insert with check (auth.uid() = user_id);
create policy "Users update own KYC" on user_kyc for update using (auth.uid() = user_id);
create policy "t admins edit profiles" on profiles for update using (auth.uid() = id or is_admin());
create policy "t own lodges" on listings for all using (auth.uid() = owner_id) with check (auth.uid() = owner_id);
grant all on user_kyc, listings, user_achievements, admin_audit_logs to anon, authenticated; grant delete on storage.objects to authenticated;
grant select, insert, update, delete on profiles to authenticated;

-- S student, H host, R rejected then tries again, V already verified host (saved links), M admin, N another admin
insert into auth.users (id, email) select ('fe000000-0000-0000-0000-00000000000' || d)::uuid, 'k' || d || '@x.co' from unnest(array['a','b','c','d','e','f']) d;
update profiles set full_name = 'Person ' || right(id::text, 1), role = case when right(id::text, 1) in ('e','f') then 'admin' else 'student' end, verification_status = 'unverified', is_verified = false, is_suspended = false, notifications_enabled = true where id::text like 'fe000000-%';
update profiles set verification_status = 'verified', is_verified = true where id = 'fe000000-0000-0000-0000-00000000000d';
create function pg_temp.id(p text) returns text language sql as $$ select 'fe000000-0000-0000-0000-00000000000' || case p when 'S' then 'a' when 'H' then 'b' when 'R' then 'c' when 'V' then 'd' when 'M' then 'e' else 'f' end $$;
insert into storage.objects (bucket_id, name) select 'verification-docs', pg_temp.id(p) || '/' || f from unnest(array['S','H','R','V','M']) p, unnest(array['id.jpg','selfie.jpg','nin.jpg','house.jpg','id2.jpg','selfie2.jpg']) f;
insert into user_kyc (user_id, status, nin_url, property_doc_url) values (pg_temp.id('V')::uuid, 'verified',
  'https://old.example/storage/v1/object/sign/verification-docs/' || pg_temp.id('V') || '/nin.jpg?token=abc', 'https://old.example/storage/v1/object/sign/verification-docs/' || pg_temp.id('V') || '/house.jpg?token=abc');
insert into listings (id, owner_id, title, is_verified) values ('fe000000-0000-0000-0000-0000000000d1', pg_temp.id('V')::uuid, 'V lodge', true), ('fe000000-0000-0000-0000-0000000000b1', pg_temp.id('H')::uuid, 'H lodge', false);

create function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got = want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
create function pg_temp.try(p text, q text) returns text language plpgsql as $$ declare n int; h text; begin
  perform set_config('request.jwt.claim.sub', pg_temp.id(p), false); set local role authenticated;
  execute q; get diagnostics n = row_count; reset role; return n::text;
  exception when insufficient_privilege then reset role; return 'refused';
    when raise_exception or invalid_parameter_value or serialization_failure then get stacked diagnostics h = pg_exception_hint; reset role; return coalesce(nullif(h, ''), 'no: ' || sqlerrm); end $$;
-- Sends documents the way both apps do: an upsert that names only the columns it has
create function pg_temp.send(p text, cols text, files text[], extra text default '', owner text default null) returns text language plpgsql as $$ declare c text[] := string_to_array(cols, ','); begin
  return pg_temp.try(p, format('insert into user_kyc (user_id, status, submitted_at, %s) values (%L, ''pending'', now(), %s) on conflict (user_id) do update set status = excluded.status, submitted_at = excluded.submitted_at, %s',
    cols, pg_temp.id(p), (select string_agg(case when c[i] = 'matric_number' then quote_literal(files[i]) else quote_literal(extra || pg_temp.id(coalesce(owner, p)) || '/' || files[i]) end, ',' order by i) from generate_subscripts(c, 1) i),
    (select string_agg(x || ' = excluded.' || x, ', ') from unnest(c) x))); end $$;
create function pg_temp.badge(t text) returns text language sql volatile as $$ select is_verified::text from listings where title = t $$;
create function pg_temp.st(p text) returns text language sql as $$ select coalesce(k.status, '-') || '/' || p2.verification_status || '/' || p2.is_verified from profiles p2 left join user_kyc k on k.user_id = p2.id where p2.id = pg_temp.id(p)::uuid $$;
create function pg_temp.decide(a text, p text, s text, why text default null, seen text default 'null') returns text language sql as $$
  select pg_temp.try(a, format('select admin_set_kyc_status(%L, %L, %L, %s)', pg_temp.id(p), s, why, seen)) $$;

begin;
select pg_temp.ok('before: anyone can approve themselves', pg_temp.try('S', format('insert into user_kyc (user_id, status) values (%L, ''approved'')', pg_temp.id('S'))), '1');
select pg_temp.ok('before: a host can badge their own lodge', pg_temp.try('H', 'update listings set is_verified = true where title = ''H lodge'''), '1');
rollback;
\i kyc_rules.sql
\i kyc_rules.sql
select pg_temp.ok('people already verified stay verified', pg_temp.st('V'), 'verified/verified/true');
select pg_temp.ok('their saved links become file paths', (select nin_url || ' ' || kind from user_kyc where user_id = pg_temp.id('V')::uuid), pg_temp.id('V') || '/nin.jpg host');

-- Sending documents
select pg_temp.ok('no photos, no check', pg_temp.try('S', format('insert into user_kyc (user_id, status) values (%L, ''approved'')', pg_temp.id('S'))), 'kyc_incomplete');
select pg_temp.ok('an ID without a selfie is refused', pg_temp.send('S', 'student_id_url,matric_number', array['id.jpg','ABC/123']), 'kyc_incomplete');
select pg_temp.ok('a student needs a matric number', pg_temp.send('S', 'student_id_url,selfie_with_id_url', array['id.jpg','selfie.jpg']), 'kyc_matric');
select pg_temp.ok('someone else''s photos are refused', pg_temp.send('S', 'student_id_url,selfie_with_id_url,matric_number', array['id.jpg','selfie.jpg','ABC/123'], '', 'H'), 'kyc_missing_file');
select pg_temp.ok('a photo that never uploaded is refused', pg_temp.send('S', 'student_id_url,selfie_with_id_url,matric_number', array['id.jpg','gone.jpg','ABC/123']), 'kyc_missing_file');
select pg_temp.ok('"in review" without documents doesn''t stick', pg_temp.try('S', format('update profiles set verification_status = ''pending'' where id = %L', pg_temp.id('S'))) || pg_temp.st('S'), '1-/unverified/false');
select pg_temp.ok('a student can send documents (Android sends full links)', pg_temp.send('S', 'student_id_url,selfie_with_id_url,matric_number', array['id.jpg','selfie.jpg','abc/ 123'], 'https://api.example/storage/v1/object/sign/verification-docs/'), '1');
select pg_temp.ok('it''s in review everywhere, stored cleanly', pg_temp.st('S') || (select ' ' || kind || ' ' || matric_number || ' ' || (student_id_url = pg_temp.id('S') || '/id.jpg') from user_kyc where user_id = pg_temp.id('S')::uuid), 'pending/pending/false student ABC/123 true');
select pg_temp.ok('admins are told', (select count(*)::text from notifications where title = 'New ID check waiting' and user_id::text like 'fe0%'), '2');
select pg_temp.ok('the Android app''s next step still works', pg_temp.try('S', format('update profiles set verification_status = ''pending'' where id = %L', pg_temp.id('S'))), '1');
select pg_temp.ok('self-approving is refused', pg_temp.try('S', 'update user_kyc set status = ''verified'''), 'kyc_in_review');
select pg_temp.ok('swapping photos during review is refused', pg_temp.send('S', 'nin_url,property_doc_url', array['nin.jpg','house.jpg']), 'kyc_in_review');
select pg_temp.ok('changing the name during review is refused', pg_temp.try('S', format('update profiles set full_name = ''Other'' where id = %L', pg_temp.id('S'))), 'kyc_in_review');
select pg_temp.ok('saving the rest of the profile works', pg_temp.try('S', format('update profiles set full_name = full_name, bio = ''hi'' where id = %L', pg_temp.id('S'))), '1');
select pg_temp.ok('photos in review can''t be deleted, others can', pg_temp.try('S', 'delete from storage.objects where bucket_id = ''verification-docs'''), '4');
select pg_temp.ok('nobody else sees the check', pg_temp.try('H', 'select 1 from user_kyc'), '0');

-- Deciding
select pg_temp.ok('a user can''t decide', pg_temp.decide('H', 'S', 'verified'), 'refused');
select pg_temp.ok('an admin can''t delete photos during review', pg_temp.try('M', format('delete from storage.objects where name like %L', pg_temp.id('S') || '/%')), '0');
select pg_temp.ok('a refusal needs a reason', pg_temp.decide('M', 'S', 'rejected', '  '), 'no: Please give a reason, so they know what to fix.');
select pg_temp.ok('an out-of-date screen is refused', pg_temp.decide('M', 'S', 'verified', null, '''2020-01-01'''), 'no: They sent new documents since you opened this. Please look again.');
select pg_temp.ok('no check, no approval', pg_temp.decide('M', 'H', 'verified'), 'no: There are no documents to approve.');
update profiles set is_suspended = true where id = pg_temp.id('N')::uuid;
select pg_temp.ok('a suspended admin can''t decide', pg_temp.decide('N', 'S', 'verified'), 'refused');
update profiles set is_suspended = false where id = pg_temp.id('N')::uuid;
select pg_temp.ok('an admin approves', pg_temp.decide('M', 'S', 'approved', null, '(select submitted_at from public.user_kyc where user_id = ''' || pg_temp.id('S') || ''')') || ' ' || pg_temp.st('S'), '1 verified/verified/true');
select pg_temp.ok('approving is recorded', (select admin_name || ' ' || (details::jsonb->>'new_status') from admin_audit_logs where target_user_id = pg_temp.id('S')::uuid), 'Person e verified');
select pg_temp.ok('swapping photos after approval is refused', pg_temp.send('V', 'nin_url,selfie_with_id_url', array['nin.jpg','selfie.jpg']), 'kyc_already_verified');
select pg_temp.ok('a verified student isn''t a verified host', pg_temp.try('S', format('insert into listings (owner_id, title, is_verified) values (%L, ''S lodge'', true)', pg_temp.id('S'))) || pg_temp.badge('S lodge'), '1false');

-- Hosts
select pg_temp.ok('a host can''t badge their own lodge', pg_temp.try('H', 'update listings set is_verified = true where title = ''H lodge''') || pg_temp.badge('H lodge'), '1false');
select pg_temp.ok('a host sends documents', pg_temp.send('H', 'nin_url,property_doc_url', array['nin.jpg','house.jpg']), '1');
select set_config('request.jwt.claim.sub', pg_temp.id('M'), false) \g /dev/null
select pg_temp.ok('the reviewer is warned there''s no selfie', (admin_kyc_review(pg_temp.id('H')::uuid)->'warnings'->>0 like 'No selfie%')::text, 'true');
select pg_temp.ok('approving a host badges their lodges', pg_temp.decide('M', 'H', 'verified') || pg_temp.badge('H lodge'), '1true');
select pg_temp.ok('editing a lodge keeps the badge', pg_temp.try('H', 'update listings set title = ''H lodge 2'' where title = ''H lodge''') || pg_temp.badge('H lodge 2'), '1true');
select pg_temp.ok('a verified host''s new lodge gets it', pg_temp.try('V', format('insert into listings (owner_id, title) values (%L, ''V new'')', pg_temp.id('V'))) || pg_temp.badge('V new'), '1true');
select pg_temp.ok('taking it away needs a reason and clears every lodge', pg_temp.decide('M', 'H', 'rejected', 'Fake paper') || ' ' || pg_temp.st('H') || ' ' || pg_temp.badge('H lodge 2'), '1 rejected/rejected/false false');

-- Trying again
select pg_temp.ok('a resident sends documents', pg_temp.send('R', 'nin_url,selfie_with_id_url', array['nin.jpg','selfie.jpg']), '1');
select pg_temp.ok('an admin refuses', pg_temp.decide('M', 'R', 'rejected', 'Blurry'), '1');
select pg_temp.ok('they see why', (select rejection_reason from user_kyc where user_id = pg_temp.id('R')::uuid), 'Blurry');
select pg_temp.ok('the same photos again are refused', pg_temp.try('R', 'update user_kyc set status = ''pending'''), 'kyc_incomplete');
select pg_temp.ok('they can send new ones as a student', pg_temp.send('R', 'student_id_url,selfie_with_id_url,matric_number', array['id2.jpg','selfie2.jpg','ABC/123']), '1');
select pg_temp.ok('nothing is left from the first try', (select kind || coalesce(nin_url, ' -') || coalesce(rejection_reason, ' -') || coalesce(reviewed_by::text, ' -') from user_kyc where user_id = pg_temp.id('R')::uuid), 'student - - -');
select set_config('request.jwt.claim.sub', pg_temp.id('M'), false) \g /dev/null
select pg_temp.ok('the reviewer sees the shared matric number and the refusal', (select string_agg(left(x, 24), '; ') from jsonb_array_elements_text(admin_kyc_review(pg_temp.id('R')::uuid)->'warnings') x), 'Another account used the; Refused or revoked befor');

-- Admins' own checks, deleting photos and accounts
select pg_temp.ok('an admin sends their own documents', pg_temp.send('M', 'nin_url,selfie_with_id_url', array['nin.jpg','selfie.jpg']), '1');
select pg_temp.ok('they can''t approve themselves', pg_temp.decide('M', 'M', 'verified'), 'refused');
select pg_temp.ok('nor by changing the row', pg_temp.try('M', format('update user_kyc set status = ''verified'' where user_id = %L', pg_temp.id('M'))), 'kyc_in_review');
select pg_temp.ok('another admin can', pg_temp.decide('N', 'M', 'verified'), '1');
select pg_temp.ok('an admin can''t mark themselves verified by editing their profile', pg_temp.try('N', format('update profiles set is_verified = true where id = %L', pg_temp.id('N'))), 'refused');
select pg_temp.ok('nor through the status', pg_temp.try('N', format('update profiles set verification_status = ''verified'' where id = %L', pg_temp.id('N'))), 'refused');
select pg_temp.ok('nor someone else', pg_temp.try('N', format('update profiles set is_verified = true, verification_status = ''verified'' where id = %L', pg_temp.id('H'))), 'refused');
select pg_temp.ok('nor remove a badge that way', pg_temp.try('N', format('update profiles set is_verified = false where id = %L', pg_temp.id('S'))), 'refused');
select pg_temp.ok('admins can still suspend and edit people', pg_temp.try('N', format('update profiles set is_suspended = true, full_name = ''Renamed'' where id = %L', pg_temp.id('H'))) || pg_temp.st('N'), '1-/unverified/false');
update storage.objects set name = pg_temp.id('S') || '/paper.jpg' where name = pg_temp.id('S') || '/id.jpg';
insert into storage.objects (bucket_id, name) values ('verification-docs', pg_temp.id('S') || '/id.jpg');
insert into academic_materials (course_code, file_url) values ('KYC 101', 'https://api.example/storage/v1/object/public/verification-docs/' || pg_temp.id('S') || '/paper.jpg');
select pg_temp.ok('photos must be gone before they''re marked deleted', pg_temp.try('M', format('select admin_kyc_documents_deleted(%L)', pg_temp.id('S'))), 'no: Some of the photos are still there. Please try again.');
select pg_temp.ok('an admin deletes the photos after deciding', pg_temp.try('M', format('delete from storage.objects where bucket_id = ''verification-docs'' and name like %L', pg_temp.id('S') || '/%')) || pg_temp.try('M', format('select admin_kyc_documents_deleted(%L)', pg_temp.id('S'))), '21');
select pg_temp.ok('a study paper in the same folder is kept', (select string_agg(split_part(name, '/', 2), ',') from storage.objects where name like pg_temp.id('S') || '/%'), 'paper.jpg');
select pg_temp.ok('its owner can''t delete it by mistake either', pg_temp.try('S', 'delete from storage.objects where bucket_id = ''verification-docs'''), '0');
select pg_temp.ok('the person stays verified', pg_temp.st('S') || (select coalesce(student_id_url, ' no photo') from user_kyc where user_id = pg_temp.id('S')::uuid), 'verified/verified/true no photo');
select pg_temp.ok('nobody can award themselves the verified achievement', pg_temp.try('H', format('insert into user_achievements values (%L, ''verified_student'')', pg_temp.id('H'))), 'refused');
select pg_temp.ok('other achievements still work', pg_temp.try('H', format('insert into user_achievements values (%L, ''first_sale'')', pg_temp.id('H'))), '1');
select pg_temp.ok('visitors can''t reach the checks', has_table_privilege('anon', 'user_kyc', 'select')::text || has_function_privilege('anon', 'admin_kyc_review(uuid)', 'execute')::text, 'falsefalse');
select set_config('request.jwt.claim.sub', '', false) \g /dev/null
delete from listings where owner_id = pg_temp.id('V')::uuid; delete from profiles where id = pg_temp.id('V')::uuid;
select pg_temp.ok('deleting an account deletes its check', (select count(*)::text from user_kyc where user_id = pg_temp.id('V')::uuid), '0');
create policy "surprise kyc" on user_kyc for update using (true);
\set ON_ERROR_STOP off
begin;
\i kyc_rules.sql
rollback;
select pg_temp.ok('an unknown rule stops the script', (select count(*)::text from pg_policies where policyname = 'surprise kyc'), '1');
