-- Plaza Auth, Profiles & Verification Schema

-- Enable UUID extension if not already enabled
create extension if not exists "uuid-ossp";

-- Verification Status Enum
create type verification_status as enum ('unverified', 'pending', 'verified', 'rejected');

-- Create the profiles table
create table public.profiles (
  id uuid references auth.users on delete cascade primary key,
  full_name text,
  role text check (role in ('student', 'landlord', 'both')),
  
  -- Verification Fields
  verification_status verification_status default 'unverified',
  student_id_url text,
  nin_url text,
  property_doc_url text,
  rejection_reason text,
  verified_at timestamp with time zone,
  
  is_verified boolean default false, -- kept for backward compatibility / simplicity
  is_admin boolean default false,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Set up Row Level Security (RLS)
alter table public.profiles enable row level security;

-- Create policies
create policy "Public profiles are viewable by everyone."
  on profiles for select
  using ( true );

create policy "Users can insert their own profile."
  on profiles for insert
  with check ( auth.uid() = id );

create policy "Users can update own profile."
  on profiles for update
  using ( auth.uid() = id );

-- Set up Realtime
alter publication supabase_realtime add table public.profiles;

-- ----------------------------------------------------------------------------
-- Storage Bucket for Verification Docs
-- ----------------------------------------------------------------------------

-- Insert a private bucket named 'verification-docs'
insert into storage.buckets (id, name, public) 
values ('verification-docs', 'verification-docs', false);

-- Set up Storage RLS
create policy "Users can upload their own verification docs."
  on storage.objects for insert
  with check ( bucket_id = 'verification-docs' and auth.uid() = owner );

create policy "Users can read their own verification docs."
  on storage.objects for select
  using ( bucket_id = 'verification-docs' and auth.uid() = owner );

-- Admins will need a policy to read all docs later.

-- ----------------------------------------------------------------------------
-- Housing Listings Table
-- ----------------------------------------------------------------------------

create table public.listings (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid references public.profiles(id) on delete cascade not null,
  title text not null,
  description text,
  category text not null, -- single_room, self_contained, shared, two_bedroom, three_bedroom
  rent_amount integer not null,
  rent_period text default 'yearly', -- yearly / monthly
  address text,
  latitude double precision,
  longitude double precision,
  amenities text[], -- array
  house_rules text,
  no_sudden_increment boolean default false,
  availability_date date,
  photos text[], -- array of storage urls
  status text default 'active', -- active, pending, rejected, rented
  is_verified boolean default false,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  updated_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Set up Row Level Security (RLS) for listings
alter table public.listings enable row level security;

-- Create policies for listings
create policy "Listings are viewable by everyone."
  on listings for select
  using ( true );

create policy "Users can insert their own listings."
  on listings for insert
  with check ( auth.uid() = owner_id );

create policy "Users can update their own listings."
  on listings for update
  using ( auth.uid() = owner_id );

-- Set up Realtime for listings
alter publication supabase_realtime add table public.listings;


-- ----------------------------------------------------------------------------
-- Storage Bucket for Listing Photos
-- ----------------------------------------------------------------------------

-- Insert a public bucket named 'listing-photos'
insert into storage.buckets (id, name, public) 
values ('listing-photos', 'listing-photos', true);

-- Set up Storage RLS for listing photos
create policy "Anyone can view listing photos."
  on storage.objects for select
  using ( bucket_id = 'listing-photos' );

create policy "Users can upload their own listing photos."
  on storage.objects for insert
  with check ( bucket_id = 'listing-photos' and auth.uid() = owner );

-- ----------------------------------------------------------------------------
-- Marketplace Listings Table
-- ----------------------------------------------------------------------------

create table public.marketplace_listings (
  id uuid primary key default gen_random_uuid(),
  seller_id uuid references public.profiles(id) on delete cascade not null,
  title text not null,
  description text,
  price integer not null,
  condition text not null, -- new, like_new, used
  category text not null, -- phones, laptops, textbooks, furniture
  photos text[], -- array of storage urls
  location_text text,
  status text default 'active', -- active, sold, pending
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

-- Set up Row Level Security (RLS) for marketplace
alter table public.marketplace_listings enable row level security;

create policy "Marketplace listings are viewable by everyone."
  on marketplace_listings for select
  using ( true );

create policy "Users can insert their own marketplace listings."
  on marketplace_listings for insert
  with check ( auth.uid() = seller_id );

create policy "Users can update their own marketplace listings."
  on marketplace_listings for update
  using ( auth.uid() = seller_id );

alter publication supabase_realtime add table public.marketplace_listings;

-- ----------------------------------------------------------------------------
-- Storage Bucket for Marketplace Photos
-- ----------------------------------------------------------------------------

insert into storage.buckets (id, name, public) 
values ('marketplace-photos', 'marketplace-photos', true);

create policy "Anyone can view marketplace photos."
  on storage.objects for select
  using ( bucket_id = 'marketplace-photos' );

create policy "Users can upload their own marketplace photos."
  on storage.objects for insert
  with check ( bucket_id = 'marketplace-photos' and auth.uid() = owner );

-- ----------------------------------------------------------------------------
-- Conversations Table
-- ----------------------------------------------------------------------------

create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  listing_id uuid, -- can be housing or marketplace
  listing_type text, -- 'housing' or 'marketplace'
  participant_1 uuid references public.profiles(id) not null,
  participant_2 uuid references public.profiles(id) not null,
  last_message_at timestamp with time zone,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  unique (listing_id, participant_1, participant_2)
);

alter table public.conversations enable row level security;

create policy "Users can view their conversations."
  on conversations for select
  using ( auth.uid() = participant_1 or auth.uid() = participant_2 );

create policy "Users can insert conversations they are part of."
  on conversations for insert
  with check ( auth.uid() = participant_1 or auth.uid() = participant_2 );

create policy "Users can update their conversations."
  on conversations for update
  using ( auth.uid() = participant_1 or auth.uid() = participant_2 );

alter publication supabase_realtime add table public.conversations;

-- ----------------------------------------------------------------------------
-- Messages Table
-- ----------------------------------------------------------------------------

create table public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid references public.conversations(id) on delete cascade not null,
  sender_id uuid references public.profiles(id) not null,
  content text not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  is_read boolean default false
);

alter table public.messages enable row level security;

create policy "Users can view messages in their conversations."
  on messages for select
  using ( 
    exists (
      select 1 from conversations c
      where c.id = messages.conversation_id
      and (c.participant_1 = auth.uid() or c.participant_2 = auth.uid())
    )
  );

create policy "Users can insert messages into their conversations."
  on messages for insert
  with check ( 
    auth.uid() = sender_id and
    exists (
      select 1 from conversations c
      where c.id = conversation_id
      and (c.participant_1 = auth.uid() or c.participant_2 = auth.uid())
    )
  );

create policy "Users can update messages in their conversations (for is_read)."
  on messages for update
  using ( 
    exists (
      select 1 from conversations c
      where c.id = messages.conversation_id
      and (c.participant_1 = auth.uid() or c.participant_2 = auth.uid())
    )
  );

alter publication supabase_realtime add table public.messages;

-- ----------------------------------------------------------------------------
-- Favorites Table
-- ----------------------------------------------------------------------------

create table public.favorites (
  id uuid primary key default gen_random_uuid(),
  user_id uuid references public.profiles(id) on delete cascade not null,
  listing_id uuid not null,
  listing_type text not null, -- 'housing' or 'marketplace'
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  unique(user_id, listing_id, listing_type)
);

alter table public.favorites enable row level security;

create policy "Users can view their own favorites."
  on favorites for select
  using ( auth.uid() = user_id );

create policy "Users can insert their own favorites."
  on favorites for insert
  with check ( auth.uid() = user_id );

create policy "Users can delete their own favorites."
  on favorites for delete
  using ( auth.uid() = user_id );

alter publication supabase_realtime add table public.favorites;

-- ----------------------------------------------------------------------------
-- Reports Table
-- ----------------------------------------------------------------------------

create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid references public.profiles(id) not null,
  listing_id uuid not null,
  listing_type text not null,
  reason text not null, -- spam, scam, wrong_info, offensive, other
  description text,
  status text default 'pending', -- pending, reviewed, resolved
  created_at timestamp with time zone default timezone('utc'::text, now()) not null
);

alter table public.reports enable row level security;

create policy "Users can insert their own reports."
  on reports for insert
  with check ( auth.uid() = reporter_id );

-- Admin Policies for Reports
create policy "Admins can view all reports."
  on reports for select
  using ( exists (select 1 from public.profiles where id = auth.uid() and is_admin = true) );

create policy "Admins can update reports."
  on reports for update
  using ( exists (select 1 from public.profiles where id = auth.uid() and is_admin = true) );

-- Admin Policies for Profiles (updating verification)
create policy "Admins can update profiles."
  on profiles for update
  using ( exists (select 1 from public.profiles where id = auth.uid() and is_admin = true) );

-- Admin Policies for Storage (viewing verification docs)
create policy "Admins can view verification docs."
  on storage.objects for select
  using ( bucket_id = 'verification-docs' and exists (select 1 from public.profiles where id = auth.uid() and is_admin = true) );

-- Admin Policies for Listings (deactivating)
create policy "Admins can update listings."
  on listings for update
  using ( exists (select 1 from public.profiles where id = auth.uid() and is_admin = true) );

create policy "Admins can update marketplace listings."
  on marketplace_listings for update
  using ( exists (select 1 from public.profiles where id = auth.uid() and is_admin = true) );

