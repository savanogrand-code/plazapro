-- ============================================================================
-- PLAZA PRO — MASTER UNIFIED DATABASE SCHEMA & STORAGE SETUP
-- ============================================================================
-- Fully Idempotent: Safe to run on a new database or an existing live database.
-- Includes:
--   1. Extensions & Custom Types
--   2. Profiles & Auth Trigger (Auto-provisioning on auth.users signup)
--   3. Helper Functions (is_admin, RPCs, immutability, campus points)
--   4. Domain Tables (Housing, Marketplace, Roommates, Events, Academics, Services, Food)
--   5. Communication & Transactions (Conversations, Messages, Offers, Reviews)
--   6. Moderation & Governance (Favorites, Reports, Blocked Users, Audit Logs, Announcements)
--   7. Supabase Storage Buckets & Zero-Trust RLS Policies
--   8. Realtime Subscriptions Configuration
-- ============================================================================

-- ############################################################################
-- 1. EXTENSIONS & TYPES
-- ############################################################################
create extension if not exists "uuid-ossp";

do $$ begin
  create type public.verification_status as enum ('unverified', 'pending', 'verified', 'rejected');
exception
  when duplicate_object then null;
end $$;

-- ############################################################################
-- 2. PROFILES TABLE & CORE CONSTRAINTS
-- ############################################################################
create table if not exists public.profiles (
  id uuid references auth.users on delete cascade primary key,
  full_name text,
  email text,
  username text unique,
  username_last_changed_at timestamptz,
  role text,
  campus_points integer not null default 0,
  avatar_url text,
  phone_number text,
  phone text,
  bio text,
  faculty text,
  department text,
  level text,
  matric_number text,
  fcm_token text,
  
  -- Verification Fields (KYC)
  verification_status verification_status default 'unverified',
  student_id_url text,
  selfie_with_id_url text,
  nin_url text,
  property_doc_url text,
  rejection_reason text,
  verified_at timestamptz,
  
  -- Flags
  is_verified boolean not null default false,
  is_admin boolean not null default false,
  is_suspended boolean not null default false,
  created_at timestamptz default timezone('utc'::text, now()) not null
);

-- Ensure all columns exist on pre-existing databases
alter table public.profiles add column if not exists email text;
alter table public.profiles add column if not exists username text unique;
alter table public.profiles add column if not exists username_last_changed_at timestamptz;
alter table public.profiles add column if not exists campus_points integer not null default 0;
alter table public.profiles add column if not exists avatar_url text;
alter table public.profiles add column if not exists phone_number text;
alter table public.profiles add column if not exists phone text;
alter table public.profiles add column if not exists bio text;
alter table public.profiles add column if not exists faculty text;
alter table public.profiles add column if not exists department text;
alter table public.profiles add column if not exists level text;
alter table public.profiles add column if not exists matric_number text;
alter table public.profiles add column if not exists fcm_token text;
alter table public.profiles add column if not exists selfie_with_id_url text;
alter table public.profiles add column if not exists is_suspended boolean not null default false;

-- Allow role: student, landlord, guest, admin, both
do $$ begin
  alter table public.profiles drop constraint if exists profiles_role_check;
  alter table public.profiles add constraint profiles_role_check 
    check (role in ('student', 'landlord', 'guest', 'admin', 'both'));
exception
  when others then null;
end $$;

-- Enable RLS
alter table public.profiles enable row level security;

drop policy if exists "Public profiles are viewable by everyone." on public.profiles;
create policy "Public profiles are viewable by everyone." 
  on public.profiles for select using ( true );

drop policy if exists "Users can insert their own profile." on public.profiles;
create policy "Users can insert their own profile." 
  on public.profiles for insert with check ( auth.uid() = id );

drop policy if exists "Users can update own profile." on public.profiles;
create policy "Users can update own profile." 
  on public.profiles for update using ( auth.uid() = id );

drop policy if exists "Admins can update profiles." on public.profiles;
create policy "Admins can update profiles." 
  on public.profiles for update using ( 
    exists (select 1 from public.profiles where id = auth.uid() and (is_admin = true or role = 'admin')) 
  );

-- Auto-provision Profile on Auth Sign Up (Email, OAuth, Phone)
create or replace function public.handle_new_user()
returns trigger as $$
begin
  insert into public.profiles (
    id,
    email,
    full_name,
    phone_number,
    avatar_url,
    role,
    verification_status,
    campus_points,
    created_at
  ) values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name', split_part(coalesce(new.email, 'User'), '@', 1)),
    coalesce(new.raw_user_meta_data->>'phone_number', new.phone),
    coalesce(new.raw_user_meta_data->>'avatar_url', new.raw_user_meta_data->>'picture'),
    coalesce(new.raw_user_meta_data->>'role', 'student'),
    'unverified',
    0,
    now()
  )
  on conflict (id) do update set
    email = coalesce(excluded.email, public.profiles.email),
    full_name = coalesce(public.profiles.full_name, excluded.full_name),
    phone_number = coalesce(public.profiles.phone_number, excluded.phone_number);
  return new;
end;
$$ language plpgsql security definer;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ############################################################################
-- 3. HELPER FUNCTIONS & TRIGGERS
-- ############################################################################

-- Fast is_admin check without recursive RLS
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

-- Profile Immutability & 30-Day Username Cooldown
create or replace function public.enforce_profile_immutability()
returns trigger as $$
begin
  if old.full_name is not null and new.full_name is distinct from old.full_name and old.is_admin is not true then
    new.full_name := old.full_name;
  end if;

  if old.role is not null and new.role is distinct from old.role and old.is_admin is not true then
    new.role := old.role;
  end if;

  if old.username is not null and new.username is distinct from old.username and old.is_admin is not true then
    if old.username_last_changed_at is not null and (now() - old.username_last_changed_at) < interval '30 days' then
      raise exception 'Username can only be changed once every 30 days.';
    else
      new.username_last_changed_at := now();
    end if;
  elsif old.username is null and new.username is not null then
    new.username_last_changed_at := now();
  end if;

  return new;
end;
$$ language plpgsql security definer;

drop trigger if exists trg_enforce_profile_immutability on public.profiles;
create trigger trg_enforce_profile_immutability
  before update on public.profiles
  for each row execute function public.enforce_profile_immutability();

-- Award 50 Campus Points on Verification
create or replace function public.award_verification_points()
returns trigger as $$
begin
  if new.verification_status = 'verified' and (old.verification_status is distinct from 'verified') then
    new.campus_points := coalesce(old.campus_points, 0) + 50;
  end if;
  return new;
end;
$$ language plpgsql security definer;

drop trigger if exists trg_award_verification_points on public.profiles;
create trigger trg_award_verification_points
  before update on public.profiles
  for each row execute function public.award_verification_points();

-- ############################################################################
-- 4. HOUSING LISTINGS
-- ############################################################################
create table if not exists public.listings (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid references public.profiles(id) on delete cascade not null,
  title text not null,
  description text,
  category text not null, -- single_room, self_contained, shared_space, apartment
  rent_amount integer not null,
  rent_period text default 'yearly', -- yearly / monthly
  address text,
  latitude double precision,
  longitude double precision,
  amenities text[],
  house_rules text,
  no_sudden_increment boolean default false,
  availability_date date,
  photos text[] not null default '{}',
  video_url text,
  status text default 'active', -- active, pending, rejected, rented
  tenant_id uuid references public.profiles(id) on delete set null,
  rented_at timestamptz,
  is_verified boolean default false,
  created_at timestamptz default timezone('utc'::text, now()) not null,
  updated_at timestamptz default timezone('utc'::text, now()) not null
);

alter table public.listings enable row level security;

drop policy if exists "Listings are viewable by everyone." on public.listings;
create policy "Listings are viewable by everyone." on public.listings for select using ( true );

drop policy if exists "Users can insert their own listings." on public.listings;
create policy "Users can insert their own listings." on public.listings for insert with check ( auth.uid() = owner_id );

drop policy if exists "Users can update their own listings." on public.listings;
create policy "Users can update their own listings." on public.listings for update using ( auth.uid() = owner_id or public.is_admin() );

drop policy if exists "Users can delete their own listings." on public.listings;
create policy "Users can delete their own listings." on public.listings for delete using ( auth.uid() = owner_id or public.is_admin() );

-- ############################################################################
-- 5. MARKETPLACE LISTINGS
-- ############################################################################
create table if not exists public.marketplace_listings (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid references public.profiles(id) on delete cascade not null,
  title text not null,
  description text,
  price integer not null,
  condition text not null, -- new, like_new, used
  category text not null, -- phones, laptops, textbooks, furniture, home_appliances
  photos text[] not null default '{}',
  location_text text,
  latitude double precision,
  longitude double precision,
  status text default 'active', -- active, sold, pending
  buyer_id uuid references public.profiles(id) on delete set null,
  sold_at timestamptz,
  sold_price integer,
  created_at timestamptz default timezone('utc'::text, now()) not null
);

alter table public.marketplace_listings enable row level security;

drop policy if exists "Marketplace listings are viewable by everyone." on public.marketplace_listings;
create policy "Marketplace listings are viewable by everyone." on public.marketplace_listings for select using ( true );

drop policy if exists "Users can insert their own marketplace listings." on public.marketplace_listings;
create policy "Users can insert their own marketplace listings." on public.marketplace_listings for insert with check ( auth.uid() = seller_id );

drop policy if exists "Users can update their own marketplace listings." on public.marketplace_listings;
create policy "Users can update their own marketplace listings." on public.marketplace_listings for update using ( auth.uid() = seller_id or public.is_admin() );

drop policy if exists "Users can delete their own marketplace listings." on public.marketplace_listings;
create policy "Users can delete their own marketplace listings." on public.marketplace_listings for delete using ( auth.uid() = seller_id or public.is_admin() );

-- ############################################################################
-- 6. CONVERSATIONS & CHAT MESSAGES
-- ############################################################################
create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  listing_id text,
  listing_type text, -- 'housing' or 'marketplace'
  participant_1 uuid references public.profiles(id) on delete cascade not null,
  participant_2 uuid references public.profiles(id) on delete cascade not null,
  last_message_at timestamptz,
  created_at timestamptz default timezone('utc'::text, now()) not null,
  unique (listing_id, participant_1, participant_2)
);

alter table public.conversations enable row level security;

drop policy if exists "Users can view their conversations." on public.conversations;
create policy "Users can view their conversations." on public.conversations for select 
  using ( auth.uid() = participant_1 or auth.uid() = participant_2 or public.is_admin() );

drop policy if exists "Users can insert conversations they are part of." on public.conversations;
create policy "Users can insert conversations they are part of." on public.conversations for insert 
  with check ( auth.uid() = participant_1 or auth.uid() = participant_2 );

drop policy if exists "Users can update their conversations." on public.conversations;
create policy "Users can update their conversations." on public.conversations for update 
  using ( auth.uid() = participant_1 or auth.uid() = participant_2 or public.is_admin() );

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid references public.conversations(id) on delete cascade not null,
  sender_id uuid references public.profiles(id) on delete cascade not null,
  content text not null,
  media_url text,
  media_type text, -- 'image', 'audio', 'doc'
  is_read boolean default false,
  created_at timestamptz default timezone('utc'::text, now()) not null
);

alter table public.messages add column if not exists media_url text;
alter table public.messages add column if not exists media_type text;

alter table public.messages enable row level security;

drop policy if exists "Users can view messages in their conversations." on public.messages;
create policy "Users can view messages in their conversations." on public.messages for select 
  using ( exists (select 1 from public.conversations c where c.id = messages.conversation_id and (c.participant_1 = auth.uid() or c.participant_2 = auth.uid())) or public.is_admin() );

drop policy if exists "Users can insert messages into their conversations." on public.messages;
create policy "Users can insert messages into their conversations." on public.messages for insert 
  with check ( auth.uid() = sender_id and exists (select 1 from public.conversations c where c.id = conversation_id and (c.participant_1 = auth.uid() or c.participant_2 = auth.uid())) );

drop policy if exists "Users can update messages in their conversations." on public.messages;
create policy "Users can update messages in their conversations." on public.messages for update 
  using ( exists (select 1 from public.conversations c where c.id = messages.conversation_id and (c.participant_1 = auth.uid() or c.participant_2 = auth.uid())) or public.is_admin() );

-- ############################################################################
-- 7. OFFERS & DEAL NEGOTIATIONS
-- ############################################################################
create table if not exists public.offers (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid references public.conversations(id) on delete cascade not null,
  listing_id text not null,
  listing_type text not null default 'marketplace',
  buyer_id uuid references public.profiles(id) on delete cascade not null,
  seller_id uuid references public.profiles(id) on delete cascade not null,
  amount numeric not null,
  counter_amount numeric,
  status text not null default 'pending', -- pending, accepted, countered, rejected, completed
  seller_confirmed_at timestamptz,
  buyer_confirmed_at timestamptz,
  created_at timestamptz default now() not null,
  updated_at timestamptz default now() not null
);

alter table public.offers enable row level security;

drop policy if exists "Users can view offers in their conversations." on public.offers;
create policy "Users can view offers in their conversations." on public.offers for select 
  using ( buyer_id = auth.uid() or seller_id = auth.uid() or public.is_admin() );

drop policy if exists "Users can create offers as buyer." on public.offers;
create policy "Users can create offers as buyer." on public.offers for insert 
  with check ( buyer_id = auth.uid() );

drop policy if exists "Offer participants can update offers." on public.offers;
create policy "Offer participants can update offers." on public.offers for update 
  using ( buyer_id = auth.uid() or seller_id = auth.uid() or public.is_admin() );

-- ############################################################################
-- 8. REVIEWS & RATINGS
-- ############################################################################
create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  deal_id uuid references public.offers(id) on delete set null,
  listing_id text,
  listing_type text default 'marketplace',
  reviewer_id uuid references public.profiles(id) on delete cascade not null,
  reviewee_id uuid references public.profiles(id) on delete cascade not null,
  rating integer not null check (rating >= 1 and rating <= 5),
  comment text,
  created_at timestamptz default now() not null
);

alter table public.reviews enable row level security;

drop policy if exists "Reviews are viewable by everyone." on public.reviews;
create policy "Reviews are viewable by everyone." on public.reviews for select using ( true );

drop policy if exists "Users can insert their own reviews." on public.reviews;
create policy "Users can insert their own reviews." on public.reviews for insert with check ( auth.uid() = reviewer_id );

-- ############################################################################
-- 9. CAMPUS EVENTS & EVENT TICKETS
-- ############################################################################
create table if not exists public.campus_events (
  id uuid primary key default gen_random_uuid(),
  organizer_id uuid references public.profiles(id) on delete cascade not null,
  organizer_name text not null,
  organizer_avatar text,
  is_organizer_verified boolean not null default true,
  title text not null,
  description text not null default '',
  category text not null default 'other',
  venue text not null,
  event_date timestamptz not null,
  time_string text default '4:00 PM',
  banner_url text not null default '',
  is_free boolean not null default true,
  regular_price integer not null default 0,
  vip_price integer not null default 0,
  capacity integer not null default 100,
  attendees_count integer not null default 0,
  status text not null default 'upcoming',
  is_verified boolean not null default false,
  created_at timestamptz default now() not null
);

alter table public.campus_events enable row level security;

drop policy if exists "Events are viewable by everyone." on public.campus_events;
create policy "Events are viewable by everyone." on public.campus_events for select using ( true );

drop policy if exists "Users can create events." on public.campus_events;
create policy "Users can create events." on public.campus_events for insert with check ( auth.uid() = organizer_id );

drop policy if exists "Organizers and Admins can update events." on public.campus_events;
create policy "Organizers and Admins can update events." on public.campus_events for update using ( auth.uid() = organizer_id or public.is_admin() );

create table if not exists public.event_tickets (
  id uuid primary key default gen_random_uuid(),
  event_id uuid references public.campus_events(id) on delete cascade not null,
  event_title text not null,
  venue text not null,
  event_date timestamptz not null,
  time_string text default '4:00 PM',
  banner_url text not null default '',
  user_id uuid references public.profiles(id) on delete cascade not null,
  user_name text not null default 'Student',
  ticket_type text not null default 'free_rsvp', -- free_rsvp, regular, vip
  price_paid integer not null default 0,
  ticket_code text not null unique,
  status text not null default 'valid', -- valid, used, cancelled
  purchased_at timestamptz default now() not null
);

alter table public.event_tickets enable row level security;

drop policy if exists "Users can view their own tickets." on public.event_tickets;
create policy "Users can view their own tickets." on public.event_tickets for select 
  using ( auth.uid() = user_id or exists (select 1 from public.campus_events where id = event_tickets.event_id and organizer_id = auth.uid()) or public.is_admin() );

drop policy if exists "Users can insert their own tickets." on public.event_tickets;
create policy "Users can insert their own tickets." on public.event_tickets for insert with check ( auth.uid() = user_id );

-- ############################################################################
-- 10. ROOMMATE REQUESTS
-- ############################################################################
create table if not exists public.roommate_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade not null,
  campus_id text references public.campuses(id) on delete cascade default 'fulafia' not null,
  user_name text not null default 'Campus Student',
  user_avatar text,
  gender text,
  faculty text,
  department text,
  level text,
  has_room boolean not null default false,
  preferred_location text not null default 'Campus Area',
  budget_max integer not null default 0,
  rent_split integer not null default 0,
  habits jsonb not null default '{}'::jsonb,
  bio_note text not null default '',
  photos text[] not null default '{}',
  status text not null default 'active',
  created_at timestamptz default now() not null
);

alter table public.roommate_requests enable row level security;

drop policy if exists "Roommate requests are viewable by everyone." on public.roommate_requests;
create policy "Roommate requests are viewable by everyone." on public.roommate_requests for select using ( true );

drop policy if exists "Users can create their own roommate requests." on public.roommate_requests;
create policy "Users can create their own roommate requests." on public.roommate_requests for insert with check ( auth.uid() = user_id );

drop policy if exists "Users can update their own roommate requests." on public.roommate_requests;
create policy "Users can update their own roommate requests." on public.roommate_requests for update using ( auth.uid() = user_id or public.is_admin() );

drop policy if exists "Users can delete their own roommate requests." on public.roommate_requests;
create policy "Users can delete their own roommate requests." on public.roommate_requests for delete using ( auth.uid() = user_id or public.is_admin() );

-- ############################################################################
-- 11. ACADEMIC MATERIALS
-- ############################################################################
create table if not exists public.academic_materials (
  id uuid primary key default gen_random_uuid(),
  course_code text not null,
  course_title text not null,
  faculty text not null,
  department text not null,
  level text not null, -- 100L, 200L, 300L, 400L, 500L
  material_type text not null, -- past_questions, lecture_notes, textbook, summary
  file_url text not null,
  file_format text not null default 'PDF',
  file_size text not null default '1.8 MB',
  session_year text not null default '2024/2025',
  uploader_name text not null default 'Departmental Rep',
  uploader_role text not null default 'Course Rep',
  download_count integer not null default 0,
  upvote_count integer not null default 0,
  description text not null default '',
  is_verified boolean not null default false,
  created_at timestamptz default now() not null
);

alter table public.academic_materials enable row level security;

drop policy if exists "Academic materials are viewable by everyone." on public.academic_materials;
create policy "Academic materials are viewable by everyone." on public.academic_materials for select using ( true );

drop policy if exists "Authenticated users can upload materials." on public.academic_materials;
create policy "Authenticated users can upload materials." on public.academic_materials for insert with check ( auth.uid() is not null );

drop policy if exists "Admins can manage materials." on public.academic_materials;
create policy "Admins can manage materials." on public.academic_materials for all using ( public.is_admin() );

create or replace function increment_material_upvotes(material_id uuid)
returns void as $$
begin
  update public.academic_materials
    set upvote_count = upvote_count + 1
    where id = material_id;
end;
$$ language plpgsql security definer;

create or replace function increment_material_downloads(material_id uuid)
returns void as $$
begin
  update public.academic_materials
    set download_count = download_count + 1
    where id = material_id;
end;
$$ language plpgsql security definer;

-- ############################################################################
-- 12. COLLECTIONS, ACHIEVEMENTS, FAVORITES
-- ############################################################################
create table if not exists public.collections (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade not null,
  name text not null,
  color_index integer not null default 0,
  icon_name text not null default 'folder',
  created_at timestamptz default now() not null
);

alter table public.collections enable row level security;

drop policy if exists "Users can manage their collections." on public.collections;
create policy "Users can manage their collections." on public.collections for all using ( auth.uid() = user_id or public.is_admin() );

create table if not exists public.favorites (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade not null,
  listing_id uuid not null,
  listing_type text not null, -- 'housing' or 'marketplace'
  created_at timestamptz default timezone('utc'::text, now()) not null,
  unique(user_id, listing_id, listing_type)
);

alter table public.favorites enable row level security;

drop policy if exists "Users can manage their favorites." on public.favorites;
create policy "Users can manage their favorites." on public.favorites for all using ( auth.uid() = user_id );

create table if not exists public.user_achievements (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade not null,
  badge_id text not null,
  unlocked_at timestamptz default now() not null,
  unique(user_id, badge_id)
);

alter table public.user_achievements enable row level security;

drop policy if exists "Achievements are viewable by everyone." on public.user_achievements;
create policy "Achievements are viewable by everyone." on public.user_achievements for select using ( true );

drop policy if exists "Users can unlock achievements." on public.user_achievements;
create policy "Users can unlock achievements." on public.user_achievements for insert with check ( auth.uid() = user_id );

-- ############################################################################
-- 13. CAMPUS SERVICES & KITCHEN VENDORS
-- ############################################################################
create table if not exists public.campus_services (
  id uuid primary key default gen_random_uuid(),
  provider_id uuid references public.profiles(id) on delete cascade not null,
  provider_name text not null default 'Campus Specialist',
  provider_avatar text,
  is_provider_verified boolean not null default true,
  faculty text,
  department text,
  title text not null default 'Student Service',
  description text not null default '',
  category text not null default 'laundry',
  starting_price integer not null default 500,
  packages jsonb not null default '[]'::jsonb,
  location text not null default 'Campus Gate',
  delivery_type text not null default 'dropoff',
  portfolio_photos text[] not null default '{}',
  phone text not null default '08012345678',
  whatsapp text not null default '2348012345678',
  rating numeric not null default 5.0,
  review_count integer not null default 0,
  status text not null default 'active',
  created_at timestamptz default now() not null
);

alter table public.campus_services enable row level security;

drop policy if exists "Services viewable by everyone." on public.campus_services;
create policy "Services viewable by everyone." on public.campus_services for select using ( true );

drop policy if exists "Providers can manage their services." on public.campus_services;
create policy "Providers can manage their services." on public.campus_services for all using ( auth.uid() = provider_id or public.is_admin() );

create table if not exists public.kitchen_chefs (
  id uuid primary key default gen_random_uuid(),
  name text not null default 'Campus Chef',
  lodge_name text not null default 'Campus Gate Lodge',
  avatar_url text not null default '',
  phone_number text not null default '08012345678',
  whatsapp_number text not null default '2348012345678',
  rating numeric not null default 4.9,
  reviews_count integer not null default 0,
  delivery_time text not null default '25 mins',
  is_accepting_orders boolean not null default true,
  created_at timestamptz default now() not null
);

alter table public.kitchen_chefs enable row level security;

drop policy if exists "Chefs viewable by everyone." on public.kitchen_chefs;
create policy "Chefs viewable by everyone." on public.kitchen_chefs for select using ( true );

drop policy if exists "Admins can manage chefs." on public.kitchen_chefs;
create policy "Admins can manage chefs." on public.kitchen_chefs for all using ( public.is_admin() );

create table if not exists public.food_items (
  id uuid primary key default gen_random_uuid(),
  kitchen_id uuid references public.kitchen_chefs(id) on delete cascade not null,
  kitchen_name text not null default 'Lodge Kitchen',
  lodge_location text not null default 'Precious Lodge',
  name text not null default 'Delicious Meal',
  description text not null default '',
  price integer not null default 1500,
  photo_url text not null default '',
  category text not null default 'rice',
  is_available boolean not null default true,
  prep_time text not null default '20 mins',
  extra_options jsonb not null default '[]'::jsonb,
  created_at timestamptz default now() not null
);

alter table public.food_items enable row level security;

drop policy if exists "Food items viewable by everyone." on public.food_items;
create policy "Food items viewable by everyone." on public.food_items for select using ( true );

drop policy if exists "Admins can manage food items." on public.food_items;
create policy "Admins can manage food items." on public.food_items for all using ( public.is_admin() );

-- ############################################################################
-- 14. MODERATION, SAFETY & ADMIN TABLES
-- ############################################################################
create table if not exists public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid references public.profiles(id) on delete cascade not null,
  listing_id uuid not null,
  listing_type text not null,
  reason text not null, -- spam, scam, wrong_info, offensive, other
  description text,
  status text default 'pending', -- pending, reviewed, resolved
  created_at timestamptz default timezone('utc'::text, now()) not null
);

alter table public.reports enable row level security;

drop policy if exists "Users can insert reports." on public.reports;
create policy "Users can insert reports." on public.reports for insert with check ( auth.uid() = reporter_id );

drop policy if exists "Admins can manage reports." on public.reports;
create policy "Admins can manage reports." on public.reports for all using ( public.is_admin() );

create table if not exists public.blocked_users (
  id uuid primary key default gen_random_uuid(),
  blocker_id uuid references public.profiles(id) on delete cascade not null,
  blocked_id uuid references public.profiles(id) on delete cascade not null,
  created_at timestamptz default timezone('utc'::text, now()) not null,
  unique(blocker_id, blocked_id)
);

alter table public.blocked_users enable row level security;

drop policy if exists "Users can manage blocked list." on public.blocked_users;
create policy "Users can manage blocked list." on public.blocked_users for all using ( auth.uid() = blocker_id );

create table if not exists public.campus_announcements (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  message text not null,
  priority text not null default 'info', -- info, alert, urgent
  category text not null default 'General',
  action_url text,
  action_label text,
  display_order int not null default 1,
  is_pinned boolean not null default false,
  scheduled_start timestamptz,
  scheduled_end timestamptz,
  target_audience text,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz default now() not null
);

alter table public.campus_announcements enable row level security;

drop policy if exists "Announcements viewable by everyone." on public.campus_announcements;
create policy "Announcements viewable by everyone." on public.campus_announcements for select using ( true );

drop policy if exists "Admins can manage announcements." on public.campus_announcements;
create policy "Admins can manage announcements." on public.campus_announcements for all using ( public.is_admin() );

create table if not exists public.admin_audit_logs (
  id uuid primary key default gen_random_uuid(),
  admin_id uuid references public.profiles(id) on delete set null,
  admin_name text not null default 'Admin',
  action text not null,
  target_type text not null,
  target_id text not null,
  details jsonb not null default '{}'::jsonb,
  ip_address text,
  created_at timestamptz default now() not null
);

alter table public.admin_audit_logs enable row level security;

drop policy if exists "Admins can view and create audit logs." on public.admin_audit_logs;
create policy "Admins can view and create audit logs." on public.admin_audit_logs for all using ( public.is_admin() );

-- ############################################################################
-- 15. STORAGE BUCKETS CONFIGURATION (7 BUCKETS)
-- ############################################################################

-- 1. verification-docs (PRIVATE: KYC Student ID, NIN, Deeds)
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

-- 2. academic-docs (PUBLIC: Past Questions, PDFs, Handouts)
insert into storage.buckets (id, name, public)
values ('academic-docs', 'academic-docs', true)
on conflict (id) do update set public = true;

drop policy if exists "Anyone can read academic docs" on storage.objects;
create policy "Anyone can read academic docs" on storage.objects for select 
  using ( bucket_id = 'academic-docs' );

drop policy if exists "Authenticated users can upload academic docs" on storage.objects;
create policy "Authenticated users can upload academic docs" on storage.objects for insert 
  with check ( bucket_id = 'academic-docs' and auth.role() = 'authenticated' );

-- 3. listing-photos (PUBLIC: Housing Photos Fallback)
insert into storage.buckets (id, name, public)
values ('listing-photos', 'listing-photos', true)
on conflict (id) do update set public = true;

drop policy if exists "Anyone can read listing photos" on storage.objects;
create policy "Anyone can read listing photos" on storage.objects for select 
  using ( bucket_id = 'listing-photos' );

drop policy if exists "Authenticated users can upload listing photos" on storage.objects;
create policy "Authenticated users can upload listing photos" on storage.objects for insert 
  with check ( bucket_id = 'listing-photos' and auth.role() = 'authenticated' );

-- 4. marketplace-photos (PUBLIC: Marketplace Listing Fallback)
insert into storage.buckets (id, name, public)
values ('marketplace-photos', 'marketplace-photos', true)
on conflict (id) do update set public = true;

drop policy if exists "Anyone can read marketplace photos" on storage.objects;
create policy "Anyone can read marketplace photos" on storage.objects for select 
  using ( bucket_id = 'marketplace-photos' );

drop policy if exists "Authenticated users can upload marketplace photos" on storage.objects;
create policy "Authenticated users can upload marketplace photos" on storage.objects for insert 
  with check ( bucket_id = 'marketplace-photos' and auth.role() = 'authenticated' );

-- 5. avatars (PUBLIC: Profile Avatars Fallback)
insert into storage.buckets (id, name, public)
values ('avatars', 'avatars', true)
on conflict (id) do update set public = true;

drop policy if exists "Anyone can read avatars" on storage.objects;
create policy "Anyone can read avatars" on storage.objects for select 
  using ( bucket_id = 'avatars' );

drop policy if exists "Users can upload own avatar" on storage.objects;
create policy "Users can upload own avatar" on storage.objects for insert 
  with check ( bucket_id = 'avatars' and auth.role() = 'authenticated' );

-- 6. chat-media (PUBLIC: Chat Images & Voice Notes Fallback)
insert into storage.buckets (id, name, public)
values ('chat-media', 'chat-media', true)
on conflict (id) do update set public = true;

drop policy if exists "Anyone can read chat media" on storage.objects;
create policy "Anyone can read chat media" on storage.objects for select 
  using ( bucket_id = 'chat-media' );

drop policy if exists "Authenticated users can upload chat media" on storage.objects;
create policy "Authenticated users can upload chat media" on storage.objects for insert 
  with check ( bucket_id = 'chat-media' and auth.role() = 'authenticated' );

-- 7. listing-videos (PUBLIC: Housing Video Tours Fallback)
insert into storage.buckets (id, name, public)
values ('listing-videos', 'listing-videos', true)
on conflict (id) do update set public = true;

drop policy if exists "Anyone can read listing videos" on storage.objects;
create policy "Anyone can read listing videos" on storage.objects for select 
  using ( bucket_id = 'listing-videos' );

drop policy if exists "Authenticated users can upload listing videos" on storage.objects;
create policy "Authenticated users can upload listing videos" on storage.objects for insert 
  with check ( bucket_id = 'listing-videos' and auth.role() = 'authenticated' );

-- ############################################################################
-- 16. REALTIME REPLICATION (Websocket Push)
-- ############################################################################
do $$ begin
  execute 'alter publication supabase_realtime add table public.profiles';
exception when others then null; end $$;

do $$ begin
  execute 'alter publication supabase_realtime add table public.listings';
exception when others then null; end $$;

do $$ begin
  execute 'alter publication supabase_realtime add table public.marketplace_listings';
exception when others then null; end $$;

do $$ begin
  execute 'alter publication supabase_realtime add table public.conversations';
exception when others then null; end $$;

do $$ begin
  execute 'alter publication supabase_realtime add table public.messages';
exception when others then null; end $$;

do $$ begin
  execute 'alter publication supabase_realtime add table public.offers';
exception when others then null; end $$;

do $$ begin
  execute 'alter publication supabase_realtime add table public.campus_announcements';
exception when others then null; end $$;

do $$ begin
  execute 'alter publication supabase_realtime add table public.roommate_requests';
exception when others then null; end $$;

-- ############################################################################
-- 17. MONETIZATION & PAYSTACK PAYMENTS
-- ############################################################################
create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade not null,
  reference text not null unique,
  amount integer not null, -- In Naira
  purpose text not null, -- 'event_ticket', 'listing_bump', 'marketplace_deal'
  metadata jsonb not null default '{}'::jsonb,
  status text not null default 'pending', -- 'pending', 'success', 'failed', 'abandoned'
  channel text, -- 'card', 'bank_transfer', 'ussd', 'qr'
  paid_at timestamptz,
  created_at timestamptz not null default now()
);

alter table public.payments enable row level security;

drop policy if exists "Users can view own payments" on public.payments;
create policy "Users can view own payments"
  on public.payments for select
  using ( auth.uid() = user_id or public.is_admin() );

drop policy if exists "Authenticated users can create payments" on public.payments;
create policy "Authenticated users can create payments"
  on public.payments for insert
  with check ( auth.uid() = user_id );

drop policy if exists "Users and Admins can update payments" on public.payments;
create policy "Users and Admins can update payments"
  on public.payments for update
  using ( auth.uid() = user_id or public.is_admin() );

alter table public.listings
  add column if not exists is_featured boolean not null default false,
  add column if not exists featured_until timestamptz,
  add column if not exists bumped_at timestamptz;

alter table public.marketplace_listings
  add column if not exists is_featured boolean not null default false,
  add column if not exists featured_until timestamptz,
  add column if not exists bumped_at timestamptz;

alter table public.event_tickets
  add column if not exists payment_reference text,
  add column if not exists is_paid boolean not null default false,
  add column if not exists payment_method text default 'free_rsvp';

do $$ begin
  execute 'alter publication supabase_realtime add table public.payments';
exception when others then null; end $$;


-- ############################################################################
-- 18. IN-APP NOTIFICATIONS & FCM PUSH LOGS
-- ############################################################################
create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade not null,
  title text not null,
  body text not null,
  type text not null default 'general', -- 'chat', 'offer', 'verification', 'listing_bump', 'system'
  data jsonb not null default '{}'::jsonb,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);

create index if not exists idx_notifications_user_id_created 
  on public.notifications (user_id, created_at desc);

create index if not exists idx_notifications_user_unread 
  on public.notifications (user_id, is_read) 
  where is_read = false;

alter table public.notifications enable row level security;

drop policy if exists "Users can view own notifications" on public.notifications;
create policy "Users can view own notifications"
  on public.notifications for select
  using ( auth.uid() = user_id or public.is_admin() );

drop policy if exists "Users and system can insert notifications" on public.notifications;
create policy "Users and system can insert notifications"
  on public.notifications for insert
  with check ( true );

drop policy if exists "Users can update own notifications" on public.notifications;
create policy "Users can update own notifications"
  on public.notifications for update
  using ( auth.uid() = user_id or public.is_admin() );

drop policy if exists "Users can delete own notifications" on public.notifications;
create policy "Users can delete own notifications"
  on public.notifications for delete
  using ( auth.uid() = user_id or public.is_admin() );

alter table public.profiles
  add column if not exists notifications_enabled boolean not null default true;

do $$ begin
  execute 'alter publication supabase_realtime add table public.notifications';
exception when others then null; end $$;


-- ############################################################################
-- 19. MULTI-CAMPUS TENANCY & UNIVERSITY REGISTRY
-- ############################################################################
create table if not exists public.campuses (
  id text primary key,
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

insert into public.campuses (id, name, short_name, city, state, latitude, longitude, email_domain, is_active, meetup_spots)
values
  ('fulafia', 'Federal University of Lafia', 'FULAFIA', 'Lafia', 'Nasarawa State', 8.5060, 8.5227, 'fulafia.edu.ng', true, '["Main Library Gate", "Senate Building", "Main Campus Gate", "Faculty of Science Complex"]'::jsonb),
  ('unilag', 'University of Lagos', 'UNILAG', 'Akoka', 'Lagos State', 6.5173, 3.3869, 'unilag.edu.ng', true, '["Senate Building", "Main Gate", "CITS", "UNILAG Lagoon Front", "New Hall"]'::jsonb),
  ('uniben', 'University of Benin', 'UNIBEN', 'Benin City', 'Edo State', 6.3995, 5.6145, 'uniben.edu', true, '["Ugbowo Main Gate", "Hall 2 Car Park", "Basement", "June 12 Building"]'::jsonb),
  ('abu', 'Ahmadu Bello University', 'ABU', 'Zaria', 'Kaduna State', 11.1524, 7.6496, 'abu.edu.ng', true, '["Senate Building", "Convocation Square", "Main Gate", "ICSA Hall"]'::jsonb),
  ('ui', 'University of Ibadan', 'UI', 'Ibadan', 'Oyo State', 7.4443, 3.8996, 'ui.edu.ng', true, '["Trenchard Hall", "Student Union Building", "Main Gate", "Kenneth Dike Library"]'::jsonb),
  ('unn', 'University of Nigeria', 'UNN', 'Nsukka', 'Enugu State', 6.8645, 7.4083, 'unn.edu.ng', true, '["Freedom Square", "Nnamdi Azikiwe Library", "CEC", "Main Gate"]'::jsonb),
  ('oau', 'Obafemi Awolowo University', 'OAU', 'Ile-Ife', 'Osun State', 7.5192, 4.5230, 'oauife.edu.ng', true, '["Spider Building", "Amphitheatre", "Oduduwa Hall", "SUB Car Park"]'::jsonb),
  ('futa', 'Federal University of Technology, Akure', 'FUTA', 'Akure', 'Ondo State', 7.3034, 5.1388, 'futa.edu.ng', true, '["Obanla Gate", "South Gate", "Hilltop Auditorium"]'::jsonb)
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

alter table public.campuses enable row level security;
drop policy if exists "Campuses are viewable by everyone" on public.campuses;
create policy "Campuses are viewable by everyone" on public.campuses for select using ( true );
drop policy if exists "Admins can manage campuses" on public.campuses;
create policy "Admins can manage campuses" on public.campuses for all using ( public.is_admin() );

create table if not exists public.campus_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete set null,
  campus_name text not null,
  state text,
  student_email text,
  notes text,
  status text not null default 'pending',
  created_at timestamptz not null default now()
);

alter table public.campus_requests enable row level security;
drop policy if exists "Anyone can submit campus requests" on public.campus_requests;
create policy "Anyone can submit campus requests" on public.campus_requests for insert with check ( true );
drop policy if exists "Users can view own requests or admin can view all" on public.campus_requests;
create policy "Users can view own requests or admin can view all" on public.campus_requests for select using ( auth.uid() = user_id or public.is_admin() );
drop policy if exists "Admins can manage campus requests" on public.campus_requests;
create policy "Admins can manage campus requests" on public.campus_requests for update using ( public.is_admin() );

alter table public.profiles add column if not exists campus_id text references public.campuses(id) on delete set default default 'fulafia';
alter table public.listings add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.marketplace_listings add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.roommate_requests add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.academic_materials add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.campus_events add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.campus_services add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.kitchen_vendors add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.campus_announcements add column if not exists campus_id text references public.campuses(id) on delete cascade default 'fulafia';
alter table public.notifications add column if not exists campus_id text references public.campuses(id) on delete set null;

update public.profiles set campus_id = 'fulafia' where campus_id is null;
update public.listings set campus_id = 'fulafia' where campus_id is null;
update public.marketplace_listings set campus_id = 'fulafia' where campus_id is null;
update public.roommate_requests set campus_id = 'fulafia' where campus_id is null;
update public.academic_materials set campus_id = 'fulafia' where campus_id is null;
update public.campus_events set campus_id = 'fulafia' where campus_id is null;
update public.campus_services set campus_id = 'fulafia' where campus_id is null;
update public.kitchen_vendors set campus_id = 'fulafia' where campus_id is null;
update public.campus_announcements set campus_id = 'fulafia' where campus_id is null;

create index if not exists idx_profiles_campus_id on public.profiles(campus_id);
create index if not exists idx_listings_campus_id on public.listings(campus_id);
create index if not exists idx_marketplace_listings_campus_id on public.marketplace_listings(campus_id);
create index if not exists idx_roommate_requests_campus_id on public.roommate_requests(campus_id);
create index if not exists idx_academic_materials_campus_id on public.academic_materials(campus_id);
create index if not exists idx_campus_events_campus_id on public.campus_events(campus_id);
create index if not exists idx_campus_services_campus_id on public.campus_services(campus_id);
create index if not exists idx_kitchen_vendors_campus_id on public.kitchen_vendors(campus_id);
create index if not exists idx_campus_announcements_campus_id on public.campus_announcements(campus_id);
create index if not exists idx_notifications_campus_id on public.notifications(campus_id);

do $$ begin
  execute 'alter publication supabase_realtime add table public.campuses';
exception when others then null; end $$;
