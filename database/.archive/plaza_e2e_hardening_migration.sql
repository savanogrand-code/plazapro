-- ############################################################################
-- PLAZA CAMPUS SUPER-APP: E2E HARDENING & RLS AUDIT MIGRATION
-- Multi-Campus Scoping, Privacy Isolation, Storage Hardening, and Fast Indexes
-- Operating Entity: BT-LINKS CYBER VENTURES (RC/BN: 8626419 | TIN: 33363106-0001)
-- ############################################################################

-- 1. Ensure campuses table exists and seed launch universities
create table if not exists public.campuses (
  id text primary key,
  name text not null,
  short_name text not null,
  city text not null,
  state text not null,
  latitude double precision not null,
  longitude double precision not null,
  email_domain text,
  is_active boolean default true not null,
  meetup_spots jsonb default '[]'::jsonb not null,
  created_at timestamptz default now() not null
);

alter table public.campuses enable row level security;
drop policy if exists "Campuses are viewable by everyone" on public.campuses;
create policy "Campuses are viewable by everyone" on public.campuses for select using ( true );

insert into public.campuses (id, name, short_name, city, state, latitude, longitude, email_domain, is_active, meetup_spots)
values
  ('fulafia', 'Federal University of Lafia', 'FULAFIA', 'Lafia', 'Nasarawa State', 8.5060, 8.5227, 'fulafia.edu.ng', true, '["Main Library Gate", "Senate Building", "Main Campus Gate", "Faculty of Science Complex"]'::jsonb),
  ('unilag', 'University of Lagos', 'UNILAG', 'Akoka, Yaba', 'Lagos State', 6.5173, 3.3869, 'unilag.edu.ng', true, '["Senate Building Foyer", "Main Library Walkway", "New Hall Bus Stop", "Faculty of Arts Quadrangle"]'::jsonb),
  ('uniben', 'University of Benin', 'UNIBEN', 'Benin City', 'Edo State', 6.4011, 5.6148, 'uniben.edu.ng', true, '["Hall 2 Car Park", "Basement Plaza", "June 12 Arcade", "Main Gate Roundabout"]'::jsonb),
  ('abu', 'Ahmadu Bello University', 'ABU', 'Zaria', 'Kaduna State', 11.1524, 7.6496, 'abu.edu.ng', true, '["Senate Building Roundabout", "Kashim Ibrahim Library Square", "Ribadu Square", "North Gate Commercial Area"]'::jsonb),
  ('ui', 'University of Ibadan', 'UI', 'Ibadan', 'Oyo State', 7.4418, 3.9004, 'ui.edu.ng', true, '["Kenneth Dike Library", "Sub Car Park", "Trenchard Hall Quadrangle", "Heritage Park"]'::jsonb),
  ('oau', 'Obafemi Awolowo University', 'OAU', 'Ile-Ife', 'Osun State', 7.5192, 4.5265, 'oau.edu.ng', true, '["Hezekiah Oluwasanmi Library Steps", "Spider Building", "Amphi Theatre Foyer", "SUB Lawn"]'::jsonb),
  ('unn', 'University of Nigeria, Nsukka', 'UNN', 'Nsukka', 'Enugu State', 6.8667, 7.4116, 'unn.edu.ng', true, '["Nnamdi Azikiwe Library", "SUB Steps", "Franco Bus Stop", "GS Building Foyer"]'::jsonb),
  ('futo', 'Federal University of Technology, Owerri', 'FUTO', 'Owerri', 'Imo State', 5.3857, 7.0427, 'futo.edu.ng', true, '["Senate Roundabout", "SEET Complex", "Old Library Square", "FUTO Junction Spot"]'::jsonb),
  ('uniport', 'University of Port Harcourt', 'UNIPORT', 'Port Harcourt', 'Rivers State', 4.9014, 6.9248, 'uniport.edu.ng', true, '["Abuja Campus Senate", "Delta Park Gate", "Choba Park Commercial Hub", "University Library Grounds"]'::jsonb),
  ('futa', 'Federal University of Technology, Akure', 'FUTA', 'Akure', 'Ondo State', 7.3043, 5.1378, 'futa.edu.ng', true, '["Senate Building Arcade", "Obanla Library Foyer", "Walkway Cafe Center", "South Gate Landmark"]'::jsonb)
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

-- 2. Multi-Campus Columns & Foreign Keys
alter table public.profiles add column if not exists campus_id text references public.campuses(id) on delete set default default 'fulafia';
alter table public.listings add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.marketplace_listings add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.roommate_requests add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.academic_materials add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.campus_events add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.campus_services add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.campus_announcements add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.notifications add column if not exists campus_id text references public.campuses(id) on delete set null;

-- Populate existing nulls with default campus
update public.profiles set campus_id = 'fulafia' where campus_id is null;
update public.listings set campus_id = 'fulafia' where campus_id is null;
update public.marketplace_listings set campus_id = 'fulafia' where campus_id is null;
update public.roommate_requests set campus_id = 'fulafia' where campus_id is null;
update public.academic_materials set campus_id = 'fulafia' where campus_id is null;
update public.campus_events set campus_id = 'fulafia' where campus_id is null;
update public.campus_services set campus_id = 'fulafia' where campus_id is null;
update public.campus_announcements set campus_id = 'fulafia' where campus_id is null;

-- 3. High-Performance Multi-Campus Indexes
create index if not exists idx_profiles_campus_id on public.profiles(campus_id);
create index if not exists idx_listings_campus_id on public.listings(campus_id);
create index if not exists idx_marketplace_listings_campus_id on public.marketplace_listings(campus_id);
create index if not exists idx_roommate_requests_campus_id on public.roommate_requests(campus_id);
create index if not exists idx_academic_materials_campus_id on public.academic_materials(campus_id);
create index if not exists idx_campus_events_campus_id on public.campus_events(campus_id);
create index if not exists idx_campus_services_campus_id on public.campus_services(campus_id);
create index if not exists idx_campus_announcements_campus_id on public.campus_announcements(campus_id);
create index if not exists idx_notifications_campus_id on public.notifications(campus_id);

-- 4. Privacy & KYC Storage Bucket RLS Hardening
insert into storage.buckets (id, name, public)
values ('verification-docs', 'verification-docs', false)
on conflict (id) do update set public = false;

drop policy if exists "Users can upload own verification docs" on storage.objects;
create policy "Users can upload own verification docs" on storage.objects for insert 
  with check ( bucket_id = 'verification-docs' and auth.uid() is not null );

drop policy if exists "Users and admins can view verification docs" on storage.objects;
create policy "Users and admins can view verification docs" on storage.objects for select 
  using (
    bucket_id = 'verification-docs' and (
      (storage.foldername(name))[1] = auth.uid()::text or public.is_admin()
    )
  );

-- 5. Safe Defaults on Generic Tables
alter table public.roommate_requests alter column user_name set default 'Campus Student';

-- 6. Realtime replication setup for multi-campus listeners
do $$ begin
  execute 'alter publication supabase_realtime add table public.campuses';
exception when others then null; end $$;

do $$ begin
  execute 'alter publication supabase_realtime add table public.campus_announcements';
exception when others then null; end $$;
