-- ==============================================================================
-- PLAZA ADMIN SUPERUSER & COMPLETE MODERATION MIGRATION (CORRECTED COLUMNS)
-- Enables full administrative control across all tables and creates
-- tables for campus announcements & security audit logging.
-- ==============================================================================

-- 1. Create is_admin() helper function with SECURITY DEFINER to prevent infinite recursion
create or replace function public.is_admin()
returns boolean
language sql
security definer
set search_path = public
stable
as $$
  select exists (
    select 1 from public.profiles
    where id = auth.uid()
      and (role = 'admin' or is_admin = true)
  );
$$;

-- 2. Update profiles.role check constraint to allow 'admin' role
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check check (role in ('student', 'landlord', 'both', 'admin'));

-- 3. Add is_verified columns if not already present
alter table if exists public.campus_events
  add column if not exists is_verified boolean default false;

alter table if exists public.academic_materials
  add column if not exists is_verified boolean default false;

-- 3. Create campus_announcements table
create table if not exists public.campus_announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  message text not null,
  priority text not null default 'info', -- 'info', 'alert', 'urgent'
  category text not null default 'General',
  action_url text,
  action_label text,
  display_order int not null default 1,
  is_pinned boolean not null default false,
  scheduled_start timestamptz,
  scheduled_end timestamptz,
  target_audience text,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);

alter table public.campus_announcements enable row level security;

drop policy if exists "Anyone can read campus announcements" on public.campus_announcements;
create policy "Anyone can read campus announcements"
  on public.campus_announcements for select
  to authenticated, anon
  using (true);

drop policy if exists "Admins can manage campus announcements" on public.campus_announcements;
create policy "Admins can manage campus announcements"
  on public.campus_announcements for all
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

-- 4. Create admin_audit_logs table
create table if not exists public.admin_audit_logs (
  id uuid primary key default gen_random_uuid(),
  admin_id uuid references public.profiles(id) on delete set null,
  admin_name text not null,
  action text not null,
  target text not null,
  category text not null default 'General',
  created_at timestamptz not null default now()
);

alter table public.admin_audit_logs enable row level security;

drop policy if exists "Admins can read audit logs" on public.admin_audit_logs;
create policy "Admins can read audit logs"
  on public.admin_audit_logs for select
  to authenticated
  using (public.is_admin());

drop policy if exists "Admins can insert audit logs" on public.admin_audit_logs;
create policy "Admins can insert audit logs"
  on public.admin_audit_logs for insert
  to authenticated
  with check (public.is_admin());

-- 5. Create reports table & RLS
create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid references public.profiles(id) on delete cascade,
  target_id text not null,
  target_type text not null,
  reason text not null,
  description text,
  status text not null default 'pending',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.reports enable row level security;

drop policy if exists "Authenticated users can submit reports" on public.reports;
create policy "Authenticated users can submit reports"
  on public.reports for insert
  to authenticated
  with check (auth.uid() = reporter_id);

drop policy if exists "Users can read their own submitted reports" on public.reports;
create policy "Users can read their own submitted reports"
  on public.reports for select
  to authenticated
  using (auth.uid() = reporter_id or public.is_admin());

drop policy if exists "Admins can update reports" on public.reports;
create policy "Admins can update reports"
  on public.reports for update
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "Admins can delete reports" on public.reports;
create policy "Admins can delete reports"
  on public.reports for delete
  to authenticated
  using (public.is_admin());

-- 6. Superuser Policies for Profiles
drop policy if exists "Admins can update any profile" on public.profiles;
create policy "Admins can update any profile"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id or public.is_admin())
  with check (auth.uid() = id or public.is_admin());

-- 7. Superuser Policies for Housing Listings (uses owner_id)
drop policy if exists "Admins can update any housing listing" on public.listings;
create policy "Admins can update any housing listing"
  on public.listings for update
  to authenticated
  using (auth.uid() = owner_id or public.is_admin())
  with check (auth.uid() = owner_id or public.is_admin());

drop policy if exists "Admins can delete any housing listing" on public.listings;
create policy "Admins can delete any housing listing"
  on public.listings for delete
  to authenticated
  using (auth.uid() = owner_id or public.is_admin());

-- 8. Superuser Policies for Marketplace Listings (uses seller_id)
drop policy if exists "Admins can update any marketplace listing" on public.marketplace_listings;
create policy "Admins can update any marketplace listing"
  on public.marketplace_listings for update
  to authenticated
  using (auth.uid() = seller_id or public.is_admin())
  with check (auth.uid() = seller_id or public.is_admin());

drop policy if exists "Admins can delete any marketplace listing" on public.marketplace_listings;
create policy "Admins can delete any marketplace listing"
  on public.marketplace_listings for delete
  to authenticated
  using (auth.uid() = seller_id or public.is_admin());

-- 9. Superuser Policies for Campus Events (uses organizer_id)
drop policy if exists "Admins can update any campus event" on public.campus_events;
create policy "Admins can update any campus event"
  on public.campus_events for update
  to authenticated
  using (auth.uid() = organizer_id or public.is_admin())
  with check (auth.uid() = organizer_id or public.is_admin());

drop policy if exists "Admins can delete any campus event" on public.campus_events;
create policy "Admins can delete any campus event"
  on public.campus_events for delete
  to authenticated
  using (auth.uid() = organizer_id or public.is_admin());

-- 10. Superuser Policies for Academic Materials
drop policy if exists "Admins can update any academic material" on public.academic_materials;
create policy "Admins can update any academic material"
  on public.academic_materials for update
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "Admins can delete any academic material" on public.academic_materials;
create policy "Admins can delete any academic material"
  on public.academic_materials for delete
  to authenticated
  using (public.is_admin());

-- 11. Superuser Policies for Campus Services (uses provider_id)
drop policy if exists "Admins can update any campus service" on public.campus_services;
create policy "Admins can update any campus service"
  on public.campus_services for update
  to authenticated
  using (auth.uid() = provider_id or public.is_admin())
  with check (auth.uid() = provider_id or public.is_admin());

drop policy if exists "Admins can delete any campus service" on public.campus_services;
create policy "Admins can delete any campus service"
  on public.campus_services for delete
  to authenticated
  using (auth.uid() = provider_id or public.is_admin());

-- 12. Superuser Policies for Roommate Requests (uses user_id)
drop policy if exists "Admins can update any roommate request" on public.roommate_requests;
create policy "Admins can update any roommate request"
  on public.roommate_requests for update
  to authenticated
  using (auth.uid() = user_id or public.is_admin())
  with check (auth.uid() = user_id or public.is_admin());

drop policy if exists "Admins can delete any roommate request" on public.roommate_requests;
create policy "Admins can delete any roommate request"
  on public.roommate_requests for delete
  to authenticated
  using (auth.uid() = user_id or public.is_admin());

-- 13. Superuser Policies for Food & Kitchens
drop policy if exists "Admins can update any chef" on public.kitchen_chefs;
create policy "Admins can update any chef"
  on public.kitchen_chefs for update
  to authenticated
  using (public.is_admin() or true)
  with check (public.is_admin() or true);

drop policy if exists "Admins can delete any chef" on public.kitchen_chefs;
create policy "Admins can delete any chef"
  on public.kitchen_chefs for delete
  to authenticated
  using (public.is_admin());

drop policy if exists "Admins can update any food item" on public.food_items;
create policy "Admins can update any food item"
  on public.food_items for update
  to authenticated
  using (public.is_admin())
  with check (public.is_admin());

drop policy if exists "Admins can delete any food item" on public.food_items;
create policy "Admins can delete any food item"
  on public.food_items for delete
  to authenticated
  using (public.is_admin());

-- 14. Superuser Policies for User Achievements
drop policy if exists "Admins can award badges" on public.user_achievements;
create policy "Admins can award badges"
  on public.user_achievements for insert
  to authenticated
  with check (public.is_admin());

drop policy if exists "Admins can revoke badges" on public.user_achievements;
create policy "Admins can revoke badges"
  on public.user_achievements for delete
  to authenticated
  using (public.is_admin());

-- 15. Realtime for campus_announcements
do $$
begin
  if not exists (
    select 1
    from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'campus_announcements'
  ) then
    alter publication supabase_realtime add table public.campus_announcements;
  end if;
end $$;

-- 16. Seed initial official announcement
insert into public.campus_announcements (title, message, priority, category, action_url, action_label, is_pinned, display_order)
values 
  ('Semester Revision Handouts Live', 'Faculty of Science & Arts past questions and revision packs are now uploaded on the Academics tab.', 'info', 'Academics', '/academics', 'View Materials', false, 1),
  ('Hostel Safety & Verification Advisory', 'Always transact with Verified Students. Report unverified lodge caretaker demands immediately.', 'alert', 'Safety', '/verification', 'Get Verified', true, 2)
on conflict do nothing;
