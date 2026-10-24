-- ############################################################################
-- PLAZA PRE-LAUNCH WAITLIST & VIP PASS GENERATION SYSTEM
-- Campus Launch: Federal University of Lafia (FULAFIA) - November 9, 2026
-- Operating Entity: BT-LINKS CYBER VENTURES (RC/BN: 8626419 | TIN: 33363106-0001)
-- ############################################################################

-- 1. Create campus_waitlist table (primary target for landing/js/countdown.js)
create table if not exists public.campus_waitlist (
  id uuid primary key default gen_random_uuid(),
  ticket_number text not null unique,
  full_name text not null,
  phone_number text not null,
  role text not null default 'Student',
  department text not null default 'General Studies',
  campus_id text references public.campuses(id) on delete set default default 'fulafia',
  source text default 'fulafia_prelaunch',
  is_notified boolean default false not null,
  notified_at timestamptz,
  metadata jsonb default '{}'::jsonb not null,
  created_at timestamptz default now() not null
);

-- 2. Create waitlist_entries table / view compatibility
create table if not exists public.waitlist_entries (
  id uuid primary key default gen_random_uuid(),
  ticket_id text not null unique,
  full_name text not null,
  phone_number text not null,
  role text not null default 'Student',
  department_level text not null default 'General Studies',
  campus_id text references public.campuses(id) on delete set default default 'fulafia',
  source text default 'fulafia_prelaunch',
  is_notified boolean default false not null,
  notified_at timestamptz,
  metadata jsonb default '{}'::jsonb not null,
  created_at timestamptz default now() not null
);

-- 3. Indexes for fast lookup and deduplication
create index if not exists idx_campus_waitlist_ticket on public.campus_waitlist(ticket_number);
create index if not exists idx_campus_waitlist_phone on public.campus_waitlist(phone_number);
create index if not exists idx_campus_waitlist_campus on public.campus_waitlist(campus_id);
create index if not exists idx_campus_waitlist_created on public.campus_waitlist(created_at desc);

create index if not exists idx_waitlist_entries_ticket on public.waitlist_entries(ticket_id);
create index if not exists idx_waitlist_entries_phone on public.waitlist_entries(phone_number);

-- 4. Row-Level Security (RLS) Configuration
alter table public.campus_waitlist enable row level security;
alter table public.waitlist_entries enable row level security;

-- Drop previous policies
drop policy if exists "Allow public anonymous submissions" on public.campus_waitlist;
drop policy if exists "Admins view campus waitlist" on public.campus_waitlist;
drop policy if exists "Admins update campus waitlist" on public.campus_waitlist;
drop policy if exists "Admins delete campus waitlist" on public.campus_waitlist;

drop policy if exists "Allow public anonymous waitlist submissions" on public.waitlist_entries;
drop policy if exists "Admins can view waitlist entries" on public.waitlist_entries;
drop policy if exists "Admins can update waitlist entries" on public.waitlist_entries;
drop policy if exists "Admins can delete waitlist entries" on public.waitlist_entries;

-- Public can submit waitlist entries (INSERT only)
create policy "Allow public anonymous submissions"
  on public.campus_waitlist
  for insert
  to anon, authenticated
  with check (
    length(trim(full_name)) >= 2 and
    length(trim(phone_number)) >= 8 and
    length(trim(ticket_number)) >= 5
  );

create policy "Allow public anonymous waitlist submissions"
  on public.waitlist_entries
  for insert
  to anon, authenticated
  with check (
    length(trim(full_name)) >= 2 and
    length(trim(phone_number)) >= 8 and
    length(trim(ticket_id)) >= 5
  );

-- Only verified admins can read waitlist entries (prevents phone number scraping)
create policy "Admins view campus waitlist"
  on public.campus_waitlist
  for select
  to authenticated
  using ( public.is_admin() );

create policy "Admins can view waitlist entries"
  on public.waitlist_entries
  for select
  to authenticated
  using ( public.is_admin() );

-- Only admins can update status
create policy "Admins update campus waitlist"
  on public.campus_waitlist
  for update
  to authenticated
  using ( public.is_admin() )
  with check ( public.is_admin() );

create policy "Admins can update waitlist entries"
  on public.waitlist_entries
  for update
  to authenticated
  using ( public.is_admin() )
  with check ( public.is_admin() );

-- 5. Public RPC Function: get_waitlist_metrics
create or replace function public.get_waitlist_metrics()
returns jsonb
language plpgsql
security definer
set search_path = public
as $$
declare
  v_db_count int;
  v_seed_offset int := 874; -- Seed count from physical campus outreach & early pledge lists
  v_total int;
  v_students int;
  v_landlords int;
  v_chefs int;
  v_merchants int;
begin
  select count(*) into v_db_count from public.campus_waitlist;
  v_total := v_db_count + v_seed_offset;

  select count(*) into v_students from public.campus_waitlist where role = 'Student';
  select count(*) into v_landlords from public.campus_waitlist where role ilike '%landlord%';
  select count(*) into v_chefs from public.campus_waitlist where role ilike '%chef%';
  select count(*) into v_merchants from public.campus_waitlist where role ilike '%merchant%';

  return jsonb_build_object(
    'total_count', v_total,
    'raw_signups', v_db_count,
    'students_count', v_students,
    'landlords_count', v_landlords,
    'chefs_count', v_chefs,
    'merchants_count', v_merchants,
    'updated_at', now()
  );
end;
$$;

grant execute on function public.get_waitlist_metrics() to anon, authenticated;
