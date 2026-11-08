-- ============================================================================
-- PLAZA PRO — SPRINT 4: MULTI-CAMPUS ARCHITECTURE MIGRATION
-- ============================================================================
-- Establishes the dynamic multi-campus registry, campus_id foreign keys,
-- campus switching, proximity geo-anchors, and campus request submission.
-- ============================================================================

-- 1. Create Campuses Registry Table
create table if not exists public.campuses (
  id text primary key, -- e.g. 'fulafia', 'unilag', 'uniben'
  name text not null,
  short_name text not null,
  city text not null,
  state text not null,
  latitude double precision not null,
  longitude double precision not null,
  email_domain text,
  logo_url text,
  is_active boolean not null default true,
  meetup_spots jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now()
);

-- Seed Initial Campuses (FULAFIA Launch Campus + Top Nigerian Universities)
insert into public.campuses (id, name, short_name, city, state, latitude, longitude, email_domain, is_active, meetup_spots)
values
  (
    'fulafia',
    'Federal University of Lafia',
    'FULAFIA',
    'Lafia',
    'Nasarawa State',
    8.5060,
    8.5227,
    'fulafia.edu.ng',
    true,
    '["Main Library Gate", "Senate Building", "Main Campus Gate", "Faculty of Science Complex"]'::jsonb
  ),
  (
    'unilag',
    'University of Lagos',
    'UNILAG',
    'Akoka',
    'Lagos State',
    6.5173,
    3.3869,
    'unilag.edu.ng',
    true,
    '["Senate Building", "Main Gate", "CITS", "UNILAG Lagoon Front", "New Hall"]'::jsonb
  ),
  (
    'uniben',
    'University of Benin',
    'UNIBEN',
    'Benin City',
    'Edo State',
    6.3995,
    5.6145,
    'uniben.edu',
    true,
    '["Ugbowo Main Gate", "Hall 2 Car Park", "Basement", "June 12 Building"]'::jsonb
  ),
  (
    'abu',
    'Ahmadu Bello University',
    'ABU',
    'Zaria',
    'Kaduna State',
    11.1524,
    7.6496,
    'abu.edu.ng',
    true,
    '["Senate Building", "Convocation Square", "Main Gate", "ICSA Hall"]'::jsonb
  ),
  (
    'ui',
    'University of Ibadan',
    'UI',
    'Ibadan',
    'Oyo State',
    7.4443,
    3.8996,
    'ui.edu.ng',
    true,
    '["Trenchard Hall", "Student Union Building", "Main Gate", "Kenneth Dike Library"]'::jsonb
  ),
  (
    'unn',
    'University of Nigeria',
    'UNN',
    'Nsukka',
    'Enugu State',
    6.8645,
    7.4083,
    'unn.edu.ng',
    true,
    '["Freedom Square", "Nnamdi Azikiwe Library", "CEC", "Main Gate"]'::jsonb
  ),
  (
    'oau',
    'Obafemi Awolowo University',
    'OAU',
    'Ile-Ife',
    'Osun State',
    7.5192,
    4.5230,
    'oauife.edu.ng',
    true,
    '["Spider Building", "Amphitheatre", "Oduduwa Hall", "SUB Car Park"]'::jsonb
  ),
  (
    'futa',
    'Federal University of Technology, Akure',
    'FUTA',
    'Akure',
    'Ondo State',
    7.3034,
    5.1388,
    'futa.edu.ng',
    true,
    '["Obanla Gate", "South Gate", "Hilltop Auditorium"]'::jsonb
  )
on conflict (id) do update set
  name = excluded.name,
  short_name = excluded.short_name,
  city = excluded.city,
  state = excluded.state,
  latitude = excluded.latitude,
  longitude = excluded.longitude,
  email_domain = excluded.email_domain,
  is_active = excluded.is_active,
  meetup_spots = excluded.meetup_spots;

-- Enable RLS on Campuses
alter table public.campuses enable row level security;

drop policy if exists "Campuses are viewable by everyone" on public.campuses;
create policy "Campuses are viewable by everyone"
  on public.campuses for select
  using ( true );

drop policy if exists "Admins can manage campuses" on public.campuses;
create policy "Admins can manage campuses"
  on public.campuses for all
  using ( public.is_admin() );

-- 2. Create Campus Expansion Requests Table
create table if not exists public.campus_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete set null,
  campus_name text not null,
  state text,
  student_email text,
  notes text,
  status text not null default 'pending', -- 'pending', 'approved', 'rejected'
  created_at timestamptz not null default now()
);

alter table public.campus_requests enable row level security;

drop policy if exists "Anyone can submit campus requests" on public.campus_requests;
create policy "Anyone can submit campus requests"
  on public.campus_requests for insert
  with check ( true );

drop policy if exists "Users can view own requests or admin can view all" on public.campus_requests;
create policy "Users can view own requests or admin can view all"
  on public.campus_requests for select
  using ( auth.uid() = user_id or public.is_admin() );

drop policy if exists "Admins can manage campus requests" on public.campus_requests;
create policy "Admins can manage campus requests"
  on public.campus_requests for update
  using ( public.is_admin() );

-- 3. Attach campus_id Foreign Key across All Domain Tables
alter table public.profiles
  add column if not exists campus_id text references public.campuses(id) on delete set default default 'fulafia';

alter table public.listings
  add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';

alter table public.marketplace_listings
  add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';

alter table public.academic_materials
  add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';

alter table public.campus_events
  add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';

alter table public.campus_services
  add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';

alter table public.kitchen_vendors
  add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';

alter table public.campus_announcements
  add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';

-- 4. Backfill Existing Data to 'fulafia'
update public.profiles set campus_id = 'fulafia' where campus_id is null;
update public.listings set campus_id = 'fulafia' where campus_id is null;
update public.marketplace_listings set campus_id = 'fulafia' where campus_id is null;
update public.academic_materials set campus_id = 'fulafia' where campus_id is null;
update public.campus_events set campus_id = 'fulafia' where campus_id is null;
update public.campus_services set campus_id = 'fulafia' where campus_id is null;
update public.kitchen_vendors set campus_id = 'fulafia' where campus_id is null;
update public.campus_announcements set campus_id = 'fulafia' where campus_id is null;

-- 5. Performance Indexes on campus_id
create index if not exists idx_profiles_campus_id on public.profiles(campus_id);
create index if not exists idx_listings_campus_id on public.listings(campus_id);
create index if not exists idx_marketplace_listings_campus_id on public.marketplace_listings(campus_id);
create index if not exists idx_academic_materials_campus_id on public.academic_materials(campus_id);
create index if not exists idx_campus_events_campus_id on public.campus_events(campus_id);
create index if not exists idx_campus_services_campus_id on public.campus_services(campus_id);
create index if not exists idx_kitchen_vendors_campus_id on public.kitchen_vendors(campus_id);
create index if not exists idx_campus_announcements_campus_id on public.campus_announcements(campus_id);

-- 6. Enable Realtime Replication
do $$ begin
  execute 'alter publication supabase_realtime add table public.campuses';
exception when others then null; end $$;
