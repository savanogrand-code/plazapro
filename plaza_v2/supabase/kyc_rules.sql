-- Identity checks (KYC): who can submit, who decides, and what a badge means (safe to run more than once). Run as supabase_admin.
--   1. People can only send documents in. Before, anyone could mark their own check "approved" and got the "You're verified" notice,
--      and a verified person could swap their documents afterwards.
--   2. A check needs the full set of photos, uploaded to the person's own private folder. It is locked while it's reviewed.
--   3. Only an admin who isn't suspended decides, never on their own check, and a refusal needs a reason.
--   4. The "Verified host" badge on a lodge comes from a host's approved check. Before, owners could switch it on themselves.
--   5. ID photos can be deleted: by the person when they're no longer needed, and by an admin after a decision.
--      Deleting an account deletes its check. A file that a study paper uses is never deleted this way.
--   6. Nobody, admins included, can mark a profile verified by editing it. It has to go through the review.
-- People and lodges that are verified now stay verified. Only photo links in existing checks are tidied (a saved link becomes a file path).

alter table public.user_kyc add column if not exists kind text;
alter table public.user_kyc add column if not exists documents_deleted_at timestamptz;

-- "https://…/verification-docs/<person>/nin-1.jpg?token=…" → "<person>/nin-1.jpg"
create or replace function public.kyc_file_path(link text)
returns text language sql immutable set search_path = '' as $$
  select nullif(regexp_replace(split_part(link, '?', 1), '^.*/verification-docs/', ''), '')
$$;

-- MCB 412's picture was uploaded to the ID folder, so some files there aren't ID photos
create or replace function public.kyc_file_is_a_paper(file text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.academic_materials m
                  where m.file_url like '%verification-docs/%' and public.kyc_file_path(m.file_url) = file)
$$;
revoke all on function public.kyc_file_is_a_paper(text) from public, anon;
grant execute on function public.kyc_file_is_a_paper(text) to authenticated;

create or replace function public.guard_kyc()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  f text;
begin
  if me is null then return new; end if; -- the server
  if tg_op = 'UPDATE' and current_setting('plaza.kyc_decision', true) = new.user_id::text then return new; end if; -- admin_set_kyc_status
  if new.user_id is distinct from me or (tg_op = 'UPDATE' and old.user_id is distinct from me) then
    raise exception 'You can only send your own documents.' using errcode = '42501';
  end if;

  if tg_op = 'UPDATE' then
    if old.status in ('approved', 'verified') then
      raise exception 'You''re already verified.' using errcode = 'P0001', hint = 'kyc_already_verified';
    elsif old.status = 'pending' then
      raise exception 'Your documents are already being reviewed.' using errcode = 'P0001', hint = 'kyc_in_review';
    end if;
    -- A new try needs new photos. Columns the app didn't send keep their old value, so an unchanged one is from the last try.
    if new.nin_url = old.nin_url then new.nin_url := null; end if;
    if new.student_id_url = old.student_id_url then new.student_id_url := null; end if;
    if new.selfie_with_id_url = old.selfie_with_id_url then new.selfie_with_id_url := null; end if;
    if new.property_doc_url = old.property_doc_url then new.property_doc_url := null; end if;
    new.id := old.id;
    new.created_at := old.created_at;
  end if;

  new.nin_url := public.kyc_file_path(new.nin_url);
  new.student_id_url := public.kyc_file_path(new.student_id_url);
  new.selfie_with_id_url := public.kyc_file_path(new.selfie_with_id_url);
  new.property_doc_url := public.kyc_file_path(new.property_doc_url);
  foreach f in array array[new.nin_url, new.student_id_url, new.selfie_with_id_url, new.property_doc_url] loop
    if f is not null and (split_part(f, '/', 1) <> me::text or not exists (
         select 1 from storage.objects o where o.bucket_id = 'verification-docs' and o.name = f)) then
      raise exception 'A photo didn''t upload. Please add it again.' using errcode = 'P0001', hint = 'kyc_missing_file';
    end if;
  end loop;

  new.matric_number := nullif(upper(regexp_replace(coalesce(new.matric_number, ''), '\s+', '', 'g')), '');
  new.kind := case
    when new.nin_url is not null and new.property_doc_url is not null then 'host'
    when new.student_id_url is not null and new.selfie_with_id_url is not null then 'student'
    when new.nin_url is not null and new.selfie_with_id_url is not null then 'resident' end;
  if new.kind is null then
    raise exception 'Please add all the photos we ask for.' using errcode = 'P0001', hint = 'kyc_incomplete';
  end if;
  if new.kind <> 'student' then
    new.matric_number := null;
  elsif length(coalesce(new.matric_number, '')) not between 4 and 40 then
    raise exception 'Please enter your matric number as it is on your ID.' using errcode = 'P0001', hint = 'kyc_matric';
  end if;

  new.status := 'pending';
  new.submitted_at := now();
  new.reviewed_at := null;
  new.reviewed_by := null;
  new.rejection_reason := null;
  new.documents_deleted_at := null;
  return new;
end $$;

-- The profile shows "in review" and admins get a notice, whichever app the documents came from
create or replace function public.kyc_submitted()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or new.status <> 'pending' or (tg_op = 'UPDATE' and old.status = 'pending') then return new; end if;
  update public.profiles set verification_status = 'pending' where id = new.user_id and verification_status <> 'pending';
  perform public.plaza_notify(p.id, 'verification', 'New ID check waiting', 'Someone sent in documents. Review them in the admin panel.', '{}')
     from public.profiles p where p.role in ('admin', 'super_admin') and not p.is_suspended and p.id <> new.user_id;
  return new;
end $$;

drop trigger if exists trg_protect_user_kyc_review_fields on public.user_kyc; -- guard_kyc does this and more
drop trigger if exists guard_kyc on public.user_kyc;
create trigger guard_kyc before insert or update on public.user_kyc for each row execute function public.guard_kyc();
drop trigger if exists kyc_submitted on public.user_kyc;
create trigger kyc_submitted after insert or update on public.user_kyc for each row execute function public.kyc_submitted();

-- Only a decision makes someone verified, "in review" needs a real submission, and the name can't change between the photo being taken and the decision
create or replace function public.guard_profile_kyc()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or current_setting('plaza.kyc_decision', true) = new.id::text then return new; end if; -- the server, or admin_set_kyc_status
  if new.verification_status = 'pending' and (tg_op = 'INSERT' or old.verification_status <> 'pending')
     and not exists (select 1 from public.user_kyc k where k.user_id = new.id and k.status = 'pending') then
    new.verification_status := case when tg_op = 'INSERT' then 'unverified' else old.verification_status end;
  end if;
  if public.is_admin() then
    -- The other triggers let admins change anything, so this is the only stop for them
    if tg_op = 'UPDATE' then
      if new.is_verified is distinct from old.is_verified
         or (new.verification_status is distinct from old.verification_status and new.verification_status <> 'pending') then
        raise exception 'Use the ID review to change who is verified.' using errcode = '42501';
      end if;
      new.verified_at := old.verified_at;
      new.rejection_reason := old.rejection_reason;
    elsif (new.is_verified or new.verification_status in ('approved', 'verified'))
      and not exists (select 1 from public.profiles p where p.id = new.id) then -- an upsert of an existing profile is checked as an update
      raise exception 'Use the ID review to change who is verified.' using errcode = '42501';
    end if;
    return new;
  end if;
  if tg_op = 'UPDATE' and old.verification_status = 'pending' and new.full_name is distinct from old.full_name then
    raise exception 'You can''t change your name while your documents are being reviewed.' using errcode = 'P0001', hint = 'kyc_in_review';
  end if;
  return new;
end $$;
drop trigger if exists guard_profile_kyc on public.profiles;
create trigger guard_profile_kyc before insert or update on public.profiles for each row execute function public.guard_profile_kyc();

-- ── Decisions ────────────────────────────────────────────
drop function if exists public.admin_set_kyc_status(uuid, text, text);
create or replace function public.admin_set_kyc_status(target_user_id uuid, new_status text, reason text default null, seen_submitted_at timestamptz default null)
returns void language plpgsql security definer set search_path = '' as $$
declare
  me public.profiles;
  k public.user_kyc;
  why text := nullif(left(trim(coalesce(reason, '')), 500), '');
begin
  select * into me from public.profiles where id = auth.uid();
  if not coalesce(public.is_admin(), false) or me.is_suspended then
    raise exception 'Only an admin can decide on ID checks.' using errcode = '42501';
  end if;
  if new_status = 'approved' then new_status := 'verified'; end if;
  if new_status not in ('verified', 'rejected', 'unverified') then
    raise exception 'Choose verified, rejected or unverified.' using errcode = '22023';
  end if;
  if target_user_id = me.id and new_status = 'verified' then
    raise exception 'You can''t approve your own ID check. Ask another admin.' using errcode = '42501';
  end if;
  if new_status = 'rejected' and why is null then
    raise exception 'Please give a reason, so they know what to fix.' using errcode = '22023';
  end if;

  select * into k from public.user_kyc where user_id = target_user_id for update;
  if new_status = 'verified' then
    if k.user_id is null or k.documents_deleted_at is not null or (k.nin_url is null and k.student_id_url is null) then
      raise exception 'There are no documents to approve.' using errcode = '22023';
    elsif k.status in ('approved', 'verified') then
      raise exception 'This person is already verified.' using errcode = '22023';
    end if;
  end if;
  if seen_submitted_at is not null and k.submitted_at is distinct from seen_submitted_at then
    raise exception 'They sent new documents since you opened this. Please look again.' using errcode = '40001';
  end if;

  perform set_config('plaza.kyc_decision', target_user_id::text, true);
  update public.profiles set
    verification_status = new_status,
    is_verified = (new_status = 'verified'),
    verified_at = case when new_status = 'verified' then now() end,
    rejection_reason = case when new_status = 'rejected' then why end
  where id = target_user_id;
  if not found then raise exception 'That person was not found.' using errcode = '22023'; end if;

  update public.user_kyc set
    status = new_status,
    rejection_reason = case when new_status = 'rejected' then why end,
    reviewed_at = now(), reviewed_by = me.id
  where user_id = target_user_id;
  perform set_config('plaza.kyc_decision', '', true);

  if new_status <> 'verified' then
    update public.listings set is_verified = false where owner_id = target_user_id and is_verified;
  elsif k.kind = 'host' then
    update public.listings set is_verified = true where owner_id = target_user_id and not coalesce(is_verified, false);
  end if;

  insert into public.admin_audit_logs (admin_id, admin_name, action, target, target_user_id, category, details, created_at)
  values (me.id, coalesce(nullif(me.full_name, ''), 'Admin'), 'kyc_status_transition', target_user_id::text, target_user_id, 'Verification',
          jsonb_build_object('new_status', new_status, 'reason', why, 'kind', k.kind)::text, now());
end $$;

-- What a reviewer should know before deciding
create or replace function public.admin_kyc_review(target_user_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  k public.user_kyc;
  w text[] := '{}';
  n int;
begin
  if not coalesce(public.is_admin(), false) then raise exception 'Only an admin can see ID checks.' using errcode = '42501'; end if;
  select * into k from public.user_kyc where user_id = target_user_id;
  if k.user_id is null then return null; end if;
  if target_user_id = auth.uid() then w := w || 'This is your own check. Another admin has to approve it.'::text; end if;
  if k.matric_number is not null and exists (select 1 from public.user_kyc o where o.user_id <> k.user_id and upper(regexp_replace(o.matric_number, '\s+', '', 'g')) = k.matric_number) then
    w := w || 'Another account used the same matric number.'::text;
  end if;
  if k.kind = 'host' and k.selfie_with_id_url is null then
    w := w || 'No selfie was sent, so check the name on the ID and the property document with extra care.'::text;
  end if;
  select count(*) into n from public.admin_audit_logs a where a.target_user_id = k.user_id and a.action = 'kyc_status_transition' and a.details like '%"rejected"%';
  if n > 0 then w := w || format('Refused or revoked before: %s.', case when n = 1 then 'once' else n || ' times' end); end if;
  if exists (select 1 from public.profiles p where p.id = k.user_id and p.is_suspended) then w := w || 'This account is suspended.'::text; end if;
  return jsonb_build_object('kind', k.kind, 'status', k.status, 'submitted_at', k.submitted_at, 'documents_deleted_at', k.documents_deleted_at, 'warnings', to_jsonb(w));
end $$;

-- Called after the files themselves are deleted from storage. The decision stays.
create or replace function public.admin_kyc_documents_deleted(target_user_id uuid)
returns void language plpgsql security definer set search_path = '' as $$
begin
  if not coalesce(public.is_admin(), false) then raise exception 'Only an admin can do this.' using errcode = '42501'; end if;
  if exists (select 1 from storage.objects o where o.bucket_id = 'verification-docs' and split_part(o.name, '/', 1) = target_user_id::text
                 and not public.kyc_file_is_a_paper(o.name)) then
    raise exception 'Some of the photos are still there. Please try again.' using errcode = '22023';
  end if;
  perform set_config('plaza.kyc_decision', target_user_id::text, true);
  update public.user_kyc set nin_url = null, student_id_url = null, selfie_with_id_url = null, property_doc_url = null, documents_deleted_at = now()
   where user_id = target_user_id and status <> 'pending';
  perform set_config('plaza.kyc_decision', '', true);
  insert into public.admin_audit_logs (admin_id, admin_name, action, target, target_user_id, category, created_at)
  select p.id, coalesce(nullif(p.full_name, ''), 'Admin'), 'kyc_documents_deleted', target_user_id::text, target_user_id, 'Verification', now()
    from public.profiles p where p.id = auth.uid();
end $$;

revoke all on function public.guard_kyc(), public.kyc_submitted(), public.guard_profile_kyc() from public, anon, authenticated;
revoke all on function public.admin_set_kyc_status(uuid, text, text, timestamptz), public.admin_kyc_review(uuid), public.admin_kyc_documents_deleted(uuid) from public, anon;
grant execute on function public.admin_set_kyc_status(uuid, text, text, timestamptz), public.admin_kyc_review(uuid), public.admin_kyc_documents_deleted(uuid) to authenticated;

-- ── Lodge badge ──────────────────────────────────────────
create or replace function public.guard_listing_badge()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or public.is_admin() then return new; end if;
  if tg_op = 'UPDATE' then
    new.is_verified := old.is_verified and new.owner_id is not distinct from old.owner_id;
  else
    new.is_verified := exists (select 1 from public.user_kyc k join public.profiles p on p.id = k.user_id
                                where k.user_id = new.owner_id and k.kind = 'host' and k.status in ('approved', 'verified') and p.is_verified);
  end if;
  return new;
end $$;
revoke all on function public.guard_listing_badge() from public, anon, authenticated;
drop trigger if exists guard_listing_badge on public.listings;
create trigger guard_listing_badge before insert or update on public.listings for each row execute function public.guard_listing_badge();

-- ── Access ───────────────────────────────────────────────
drop policy if exists "Admins update KYC status" on public.user_kyc; -- decisions go through admin_set_kyc_status
drop policy if exists "Users submit own KYC" on public.user_kyc;
create policy "Users submit own KYC" on public.user_kyc for insert to authenticated with check (auth.uid() = user_id);
drop policy if exists "Users update own KYC" on public.user_kyc;
create policy "Users update own KYC" on public.user_kyc for update to authenticated using (auth.uid() = user_id) with check (auth.uid() = user_id);
revoke all on public.user_kyc from anon;
revoke delete, truncate, references, trigger on public.user_kyc from authenticated;

-- Photos only, up to 10 MB. The Android app sends them without a type, hence octet-stream.
update storage.buckets set public = false, file_size_limit = 10485760,
  allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp', 'image/heic', 'image/heif', 'application/octet-stream']
 where id = 'verification-docs';

drop policy if exists "Delete ID photos that aren't needed" on storage.objects;
create policy "Delete ID photos that aren't needed" on storage.objects for delete to authenticated
  using (bucket_id = 'verification-docs' and not public.kyc_file_is_a_paper(name) and (
    -- your own, unless a check being reviewed or approved uses it
    ((storage.foldername(name))[1] = auth.uid()::text and not exists (
       select 1 from public.user_kyc k where k.user_id = auth.uid() and k.status in ('pending', 'approved', 'verified')
          and name in (k.nin_url, k.student_id_url, k.selfie_with_id_url, k.property_doc_url)))
    -- an admin, once there's a decision
    or (public.is_admin() and not exists (
       select 1 from public.user_kyc k where k.user_id::text = (storage.foldername(name))[1] and k.status = 'pending'))));

-- The "verified" achievements come from an admin too
drop policy if exists "Verified achievements come from an admin" on public.user_achievements;
create policy "Verified achievements come from an admin" on public.user_achievements as restrictive for insert to authenticated
  with check (badge_id::text not in ('verified_student', 'verified_vendor') or public.is_admin());
drop policy if exists "Verified achievements come from an admin (edit)" on public.user_achievements;
create policy "Verified achievements come from an admin (edit)" on public.user_achievements as restrictive for update to authenticated
  using (true) with check (badge_id::text not in ('verified_student', 'verified_vendor') or public.is_admin());

-- Deleting an account deletes its check
do $$ begin
  if not exists (select 1 from pg_constraint where conname = 'user_kyc_person_fkey') then
    alter table public.user_kyc add constraint user_kyc_person_fkey foreign key (user_id) references public.profiles(id) on delete cascade;
  end if;
end $$;

-- ── Existing checks ──────────────────────────────────────
update public.user_kyc set
  nin_url = public.kyc_file_path(nin_url), student_id_url = public.kyc_file_path(student_id_url),
  selfie_with_id_url = public.kyc_file_path(selfie_with_id_url), property_doc_url = public.kyc_file_path(property_doc_url),
  kind = case when nin_url is not null and property_doc_url is not null then 'host'
              when student_id_url is not null and selfie_with_id_url is not null then 'student'
              when nin_url is not null and selfie_with_id_url is not null then 'resident' end
 where kind is null;

-- Stop, and undo everything above, if another way in is left
do $$
declare v text;
begin
  select string_agg(policyname, ', ') into v from pg_policies
   where (schemaname = 'public' and tablename = 'user_kyc' and policyname not in
           ('Users view own KYC', 'Admins view all KYC', 'Users submit own KYC', 'Users update own KYC'))
      or (schemaname = 'storage' and tablename = 'objects' and coalesce(qual, '') || coalesce(with_check, '') like '%verification-docs%'
          and policyname not in ('Users and admins can view verification docs', 'Users view own KYC documents', 'Users upload own KYC documents', 'Delete ID photos that aren''t needed'));
  if v is not null then raise exception 'Unexpected rules, nothing was changed: %', v; end if;
end $$;
