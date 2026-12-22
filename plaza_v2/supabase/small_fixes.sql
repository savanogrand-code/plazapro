-- Three small fixes (safe to run more than once).
--   1. The waitlist (name, email, phone) was readable by anyone. Now admins only;
--      joining it still works for everyone.
--   2. Accounts left without a profile get the normal starting one.
--   3. platform_secrets holds the service key. Row security already hides it;
--      this also takes away the table grants, so one stray policy can't expose it.

drop policy if exists "Allow anon and auth read on campus_waitlist" on public.campus_waitlist;
drop policy if exists "Admins read campus_waitlist" on public.campus_waitlist;
create policy "Admins read campus_waitlist" on public.campus_waitlist
  for select to authenticated using (public.is_admin());

insert into public.profiles (id, full_name, email, phone, phone_number, role, user_type,
                             is_verified, verification_status, campus_id, created_at, updated_at)
select u.id,
       coalesce(nullif(u.raw_user_meta_data->>'full_name', ''), nullif(u.raw_user_meta_data->>'name', ''),
                split_part(u.email, '@', 1), 'Plaza member'),
       u.email, coalesce(u.phone, ''), coalesce(u.phone, ''), 'user', 'user',
       false, 'unverified', 'fulafia', u.created_at, now()
  from auth.users u
 where not exists (select 1 from public.profiles p where p.id = u.id);

revoke all on public.platform_secrets from anon, authenticated;

