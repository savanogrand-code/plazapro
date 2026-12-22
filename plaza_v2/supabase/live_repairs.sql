-- Plaza · repairs after the 21 December SQL. Run as supabase_admin. Safe to re-run.
-- Tested by: bash plaza_v2/supabase/tests/run.sh

-- ── 1. Columns that live triggers and apps use but this server never had ───
-- Without them: sending a chat message, saving your profile and approving a
-- verification all fail with "column/record has no field".
alter table public.profiles
  add column if not exists notifications_enabled boolean not null default true,
  add column if not exists campus_points integer not null default 0,
  add column if not exists username text,
  add column if not exists username_last_changed_at timestamptz,
  add column if not exists matric_number text,
  add column if not exists rejection_reason text,
  add column if not exists verified_at timestamptz;

-- ── 2. Reads broken by hiding profiles.is_admin ────────────────────────────
-- 19 older policies read is_admin as the calling user, so reading events,
-- tickets, offers and reports, and editing a listing, failed with "permission
-- denied for table profiles". profiles.role already shows who is staff, so this
-- reveals nothing new. The other columns added above stay private.
grant select (is_admin, campus_points, username) on public.profiles to anon, authenticated;

-- Full profile rows for the admin console (staff could read these before).
create or replace function public.admin_profiles()
returns setof public.profiles
language sql stable security definer set search_path = public as $$
  select * from profiles where public.is_admin();
$$;
revoke all on function public.admin_profiles() from public, anon;
grant execute on function public.admin_profiles() to authenticated;

-- ── 3. Nobody can make themselves admin or verified ────────────────────────
-- protect_profile_roles() skipped its checks when current_user was the owner,
-- but it is SECURITY DEFINER, so current_user is ALWAYS the owner. A user could
-- delete their profile and insert it again as super_admin. Check the session
-- instead. Updates are handled by enforce_profile_immutability() below.
create or replace function public.protect_profile_roles() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op <> 'INSERT'
     or session_user in ('postgres', 'supabase_admin')
     or auth.role() = 'service_role'
     or public.is_super_admin() then
    return new;
  end if;
  if new.role in ('admin', 'super_admin', 'moderator') or new.user_type in ('admin', 'super_admin', 'moderator')
     or new.is_admin then
    raise exception 'Access denied: staff roles are given by an administrator.';
  end if;
  if new.is_verified or new.verification_status in ('approved', 'verified') then
    raise exception 'Access denied: verification is granted by campus administration.';
  end if;
  new.campus_points := 0;
  return new;
end $$;

create or replace function public.enforce_profile_immutability() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  new.updated_at := now();
  if session_user in ('postgres', 'supabase_admin') or auth.role() = 'service_role' or public.is_admin() then
    return new;
  end if;

  if old.verification_status in ('verified', 'approved') then new.full_name := old.full_name; end if;
  if new.role is distinct from old.role and new.role in ('admin', 'super_admin', 'moderator') then new.role := old.role; end if;
  if new.user_type is distinct from old.user_type and new.user_type in ('admin', 'super_admin', 'moderator') then new.user_type := old.user_type; end if;
  new.is_admin := old.is_admin;
  new.is_suspended := old.is_suspended;
  new.verified_at := old.verified_at;
  new.rejection_reason := old.rejection_reason;

  -- Users may only submit for review; staff decide the rest.
  if new.verification_status is distinct from old.verification_status
     and not (new.verification_status = 'pending' and old.verification_status in ('unverified', 'rejected')) then
    new.verification_status := old.verification_status;
  end if;
  new.is_verified := old.is_verified;

  if new.campus_points > old.campus_points then new.campus_points := old.campus_points; end if;

  if new.username is distinct from old.username then
    if old.username is not null and old.username_last_changed_at > now() - interval '30 days' then
      raise exception 'Username can only be changed once every 30 days.';
    end if;
    new.username_last_changed_at := now();
  else
    new.username_last_changed_at := old.username_last_changed_at;
  end if;
  return new;
end $$;

-- ── 4. Live chat and notifications ─────────────────────────────────────────
-- Only `campuses` was being broadcast, so new messages showed only after a reload.
do $$
declare t text;
begin
  foreach t in array array['messages', 'conversations', 'notifications'] loop
    if not exists (select 1 from pg_publication_tables
                    where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = t) then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

notify pgrst, 'reload schema';
