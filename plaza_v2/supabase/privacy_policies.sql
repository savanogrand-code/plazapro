-- Plaza · privacy fix for profiles, listings and events.
-- Run as supabase_admin (apply_v2.sh, or the Studio SQL editor). Safe to re-run.
--
-- THE PROBLEM
--   "Profiles are viewable by everyone" (qual = true) plus a table-wide SELECT
--   grant meant anyone holding the public anon key (shipped in every app build)
--   could download every user's email, phone, matric number, FCM token and
--   the URLs of their NIN / selfie-with-ID / student-ID / property documents.
--   Old allow-all policies also leaked rented/sold/delisted listings and
--   events still pending approval.
--
-- THE FIX
--   1. profiles: rows stay readable (names and avatars appear on listings,
--      chats, events), but only SAFE COLUMNS are granted to anon/authenticated.
--      Private columns are readable only via:
--        get_my_profile()           your own full row
--        get_contact_phone(user)    the other person's phone, only after an
--                                   accepted roommate request or an existing chat
--   2. listings / marketplace_listings: drop allow-all SELECT policies; the
--      existing "active, or owner, or admin" policies remain. Tenants and buyers
--      can still see items they rented or bought.
--   3. campus_events: only active events are public; organizers see their own,
--      ticket holders see theirs, admins see all.
--
-- APP IMPACT: any query that selects private profile columns, including
--   select('*') / select() on profiles, now fails with "permission denied".
--   Plaza v2 has been updated. The OLD v1 app reads profiles with select('*')
--   and will break on profile screens. Ship v2 first, or together with this.

-- (apply_v2.sh runs each file in a single transaction.)

-- ── 1. profiles: column-level privacy ─────────────────────────────────────
drop policy if exists "Public profiles are viewable by everyone." on public.profiles;
drop policy if exists "Profiles are viewable by everyone" on public.profiles;
create policy "Profiles are viewable by everyone"
  on public.profiles for select using (true);   -- rows yes; columns limited below

revoke select on public.profiles from anon, authenticated;

-- Grant every column EXCEPT the private ones, so columns added later are not
-- accidentally exposed by a forgotten list. Edit the private list here.
do $$
declare
  private_cols text[] := array[
    'email', 'phone_number', 'phone', 'matric_number', 'fcm_token',
    'student_id_url', 'selfie_with_id_url', 'nin_url', 'property_doc_url',
    'rejection_reason', 'is_admin', 'is_suspended', 'notifications_enabled',
    'username_last_changed_at'
  ];
  cols text;
begin
  select string_agg(quote_ident(column_name), ', ' order by ordinal_position)
    into cols
    from information_schema.columns
   where table_schema = 'public' and table_name = 'profiles'
     and column_name <> all (private_cols);
  execute format('grant select (%s) on public.profiles to anon, authenticated', cols);
end $$;

-- Your own full profile (settings, edit profile, verification).
create or replace function public.get_my_profile()
returns setof public.profiles
language sql stable security definer set search_path = public as $$
  select * from profiles where id = auth.uid();
$$;
revoke all on function public.get_my_profile() from public, anon;
grant execute on function public.get_my_profile() to authenticated;

-- Another user's phone number, only when there is a reason to share it.
create or replace function public.get_contact_phone(p_user uuid)
returns text
language plpgsql stable security definer set search_path = public as $$
declare me uuid := auth.uid();
begin
  if me is null then return null; end if;
  if me = p_user or public.is_admin()
     or exists (select 1 from roommate_handshakes h
                 where h.status = 'accepted'
                   and ((h.sender_id = me and h.receiver_id = p_user) or (h.sender_id = p_user and h.receiver_id = me)))
     or exists (select 1 from conversations c
                 where (c.participant_1 = me and c.participant_2 = p_user) or (c.participant_1 = p_user and c.participant_2 = me))
  then
    return (select coalesce(nullif(phone_number, ''), phone) from profiles where id = p_user);
  end if;
  return null;
end $$;
revoke all on function public.get_contact_phone(uuid) from public, anon;
grant execute on function public.get_contact_phone(uuid) to authenticated;

-- Users still UPDATE their own row (phone, bio …); trg_protect_profile_roles
-- keeps blocking is_admin / role / verification self-promotion.

-- ── 2. listings ────────────────────────────────────────────────────────────
drop policy if exists "Listings are viewable by everyone." on public.listings;
drop policy if exists "Active housing viewable by public" on public.listings;
create policy "Active housing viewable by public" on public.listings for select
  using (status = 'active' or auth.uid() = owner_id or auth.uid() = tenant_id or public.is_admin());

drop policy if exists "Marketplace listings are viewable by everyone." on public.marketplace_listings;
drop policy if exists "Active marketplace items viewable" on public.marketplace_listings;
create policy "Active marketplace items viewable" on public.marketplace_listings for select
  using (status = 'active' or auth.uid() = seller_id or auth.uid() = buyer_id or public.is_admin());

-- ── 3. campus_events ───────────────────────────────────────────────────────
-- Helper is SECURITY DEFINER so the policy doesn't recurse through
-- event_tickets' own RLS (which may look back at campus_events).
create or replace function public.holds_ticket_for(p_event uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from event_tickets where event_id = p_event and user_id = auth.uid());
$$;
revoke all on function public.holds_ticket_for(uuid) from public;
grant execute on function public.holds_ticket_for(uuid) to anon, authenticated;

drop policy if exists "Events are viewable by everyone" on public.campus_events;
drop policy if exists "Events are viewable by everyone." on public.campus_events;
drop policy if exists "Active events are public" on public.campus_events;
create policy "Active events are public" on public.campus_events for select
  using (
    status = 'active'
    or auth.uid() = organizer_id
    or public.is_admin()
    or public.holds_ticket_for(id)
  );

-- ── Report anything still allow-all on these tables ───────────────────────
do $$
declare r record;
begin
  for r in select tablename, policyname from pg_policies
            where schemaname = 'public' and cmd in ('SELECT', 'ALL') and qual = 'true'
              and tablename in ('listings', 'marketplace_listings', 'campus_events')
  loop
    raise warning 'Still allow-all: %.% — review it', r.tablename, r.policyname;
  end loop;
end $$;

