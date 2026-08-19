-- ============================================================================
-- PLAZA EXTENDED MIGRATION (FULLY IDEMPOTENT - Safe to re-run)
-- Creates 11 tables, RLS policies, RPCs, and Realtime subscriptions
-- Run this in Supabase SQL Editor AFTER the base schema
-- ============================================================================


-- ############################################################################
-- 1. OFFERS TABLE (Deal Negotiations)
-- ############################################################################
create table if not exists public.offers (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  listing_id text not null,
  listing_type text not null default 'marketplace',
  buyer_id uuid not null references public.profiles(id) on delete cascade,
  seller_id uuid not null references public.profiles(id) on delete cascade,
  amount numeric not null,
  counter_amount numeric,
  status text not null default 'pending',
  seller_confirmed_at timestamptz,
  buyer_confirmed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.offers enable row level security;

drop policy if exists "Users can view offers in their conversations." on offers;
create policy "Users can view offers in their conversations."
  on offers for select using (buyer_id = auth.uid() or seller_id = auth.uid());

drop policy if exists "Users can create offers as buyer." on offers;
create policy "Users can create offers as buyer."
  on offers for insert with check (buyer_id = auth.uid());

drop policy if exists "Offer participants can update offers." on offers;
create policy "Offer participants can update offers."
  on offers for update using (buyer_id = auth.uid() or seller_id = auth.uid());

drop policy if exists "Admins can manage all offers." on offers;
create policy "Admins can manage all offers."
  on offers for all using (
    exists (select 1 from public.profiles where id = auth.uid() and is_admin = true)
  );

do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='offers') then
    alter publication supabase_realtime add table public.offers;
  end if;
end $$;


-- ############################################################################
-- 2. REVIEWS TABLE (Post-Deal Ratings & Feedback)
-- ############################################################################
create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  deal_id uuid references public.offers(id) on delete set null,
  listing_id text,
  listing_type text default 'marketplace',
  reviewer_id uuid not null references public.profiles(id) on delete cascade,
  reviewee_id uuid not null references public.profiles(id) on delete cascade,
  rating integer not null check (rating >= 1 and rating <= 5),
  comment text,
  created_at timestamptz not null default now()
);

alter table public.reviews enable row level security;

drop policy if exists "Reviews are viewable by everyone." on reviews;
create policy "Reviews are viewable by everyone."
  on reviews for select using (true);

drop policy if exists "Users can insert their own reviews." on reviews;
create policy "Users can insert their own reviews."
  on reviews for insert with check (auth.uid() = reviewer_id);

drop policy if exists "Admins can manage all reviews." on reviews;
create policy "Admins can manage all reviews."
  on reviews for all using (
    exists (select 1 from public.profiles where id = auth.uid() and is_admin = true)
  );


-- ############################################################################
-- 3. CAMPUS EVENTS TABLE
-- ############################################################################
create table if not exists public.campus_events (
  id uuid primary key default gen_random_uuid(),
  organizer_id uuid not null references public.profiles(id) on delete cascade,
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
  capacity integer not null default 200,
  attendees_count integer not null default 0,
  status text not null default 'active',
  created_at timestamptz not null default now()
);

alter table public.campus_events enable row level security;

drop policy if exists "Events are viewable by everyone." on campus_events;
create policy "Events are viewable by everyone."
  on campus_events for select using (true);

drop policy if exists "Users can create their own events." on campus_events;
create policy "Users can create their own events."
  on campus_events for insert with check (auth.uid() = organizer_id);

drop policy if exists "Users can update their own events." on campus_events;
create policy "Users can update their own events."
  on campus_events for update using (auth.uid() = organizer_id);

drop policy if exists "Admins can manage all events." on campus_events;
create policy "Admins can manage all events."
  on campus_events for all using (
    exists (select 1 from public.profiles where id = auth.uid() and is_admin = true)
  );

do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='campus_events') then
    alter publication supabase_realtime add table public.campus_events;
  end if;
end $$;


-- ############################################################################
-- 4. EVENT TICKETS TABLE (QR Tickets & RSVPs)
-- ############################################################################
create table if not exists public.event_tickets (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.campus_events(id) on delete cascade,
  event_title text not null,
  venue text not null,
  event_date timestamptz not null,
  time_string text default '4:00 PM',
  banner_url text not null default '',
  user_id uuid not null references public.profiles(id) on delete cascade,
  user_name text not null default 'Student',
  ticket_type text not null default 'free_rsvp',
  price_paid integer not null default 0,
  ticket_code text not null unique,
  status text not null default 'valid',
  purchased_at timestamptz not null default now()
);

alter table public.event_tickets enable row level security;

drop policy if exists "Users can view their own tickets." on event_tickets;
create policy "Users can view their own tickets."
  on event_tickets for select using (auth.uid() = user_id);

drop policy if exists "Event organizers can view attendees." on event_tickets;
create policy "Event organizers can view attendees."
  on event_tickets for select using (
    exists (select 1 from public.campus_events where id = event_tickets.event_id and organizer_id = auth.uid())
  );

drop policy if exists "Users can purchase tickets." on event_tickets;
create policy "Users can purchase tickets."
  on event_tickets for insert with check (auth.uid() = user_id);

drop policy if exists "Event organizers can update ticket status." on event_tickets;
create policy "Event organizers can update ticket status."
  on event_tickets for update using (
    exists (select 1 from public.campus_events where id = event_tickets.event_id and organizer_id = auth.uid())
  );

drop policy if exists "Admins can manage all tickets." on event_tickets;
create policy "Admins can manage all tickets."
  on event_tickets for all using (
    exists (select 1 from public.profiles where id = auth.uid() and is_admin = true)
  );


-- ############################################################################
-- 5. ACADEMIC MATERIALS TABLE
-- ############################################################################
create table if not exists public.academic_materials (
  id uuid primary key default gen_random_uuid(),
  course_code text not null,
  course_title text not null,
  faculty text not null,
  department text not null,
  level text not null,
  material_type text not null default 'past_question',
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
  created_at timestamptz not null default now()
);

alter table public.academic_materials enable row level security;

drop policy if exists "Academic materials are viewable by everyone." on academic_materials;
create policy "Academic materials are viewable by everyone."
  on academic_materials for select using (true);

drop policy if exists "Authenticated users can upload materials." on academic_materials;
create policy "Authenticated users can upload materials."
  on academic_materials for insert with check (auth.uid() is not null);

drop policy if exists "Admins can manage all materials." on academic_materials;
create policy "Admins can manage all materials."
  on academic_materials for all using (
    exists (select 1 from public.profiles where id = auth.uid() and is_admin = true)
  );

-- RPC: Increment upvotes
create or replace function increment_material_upvotes(material_id uuid)
returns void as $$
begin
  update public.academic_materials
    set upvote_count = upvote_count + 1
    where id = material_id;
end;
$$ language plpgsql security definer;

-- RPC: Increment downloads
create or replace function increment_material_downloads(material_id uuid)
returns void as $$
begin
  update public.academic_materials
    set download_count = download_count + 1
    where id = material_id;
end;
$$ language plpgsql security definer;


-- ############################################################################
-- 6. CAMPUS SERVICES TABLE
-- ############################################################################
create table if not exists public.campus_services (
  id uuid primary key default gen_random_uuid(),
  provider_id uuid not null references public.profiles(id) on delete cascade,
  provider_name text not null default 'Campus Specialist',
  provider_avatar text,
  is_provider_verified boolean not null default true,
  faculty text,
  department text,
  title text not null default 'Student Service',
  description text not null default '',
  category text not null default 'barbering',
  starting_price integer not null default 1500,
  packages jsonb not null default '[]'::jsonb,
  location text not null default 'Campus Environs',
  delivery_type text not null default 'hostel_visit',
  portfolio_photos text[] not null default '{}',
  phone text not null default '08000000000',
  whatsapp text not null default '2348000000000',
  rating numeric not null default 5.0,
  review_count integer not null default 0,
  status text not null default 'active',
  created_at timestamptz not null default now()
);

alter table public.campus_services enable row level security;

drop policy if exists "Services are viewable by everyone." on campus_services;
create policy "Services are viewable by everyone."
  on campus_services for select using (true);

drop policy if exists "Users can create their own services." on campus_services;
create policy "Users can create their own services."
  on campus_services for insert with check (auth.uid() = provider_id);

drop policy if exists "Users can update their own services." on campus_services;
create policy "Users can update their own services."
  on campus_services for update using (auth.uid() = provider_id);

drop policy if exists "Users can delete their own services." on campus_services;
create policy "Users can delete their own services."
  on campus_services for delete using (auth.uid() = provider_id);

drop policy if exists "Admins can manage all services." on campus_services;
create policy "Admins can manage all services."
  on campus_services for all using (
    exists (select 1 from public.profiles where id = auth.uid() and is_admin = true)
  );


-- ############################################################################
-- 7. ROOMMATE REQUESTS TABLE
-- ############################################################################
create table if not exists public.roommate_requests (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  user_name text not null default 'FULAFIA Student',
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
  created_at timestamptz not null default now()
);

alter table public.roommate_requests enable row level security;

drop policy if exists "Roommate requests are viewable by everyone." on roommate_requests;
create policy "Roommate requests are viewable by everyone."
  on roommate_requests for select using (true);

drop policy if exists "Users can create their own roommate requests." on roommate_requests;
create policy "Users can create their own roommate requests."
  on roommate_requests for insert with check (auth.uid() = user_id);

drop policy if exists "Users can update their own roommate requests." on roommate_requests;
create policy "Users can update their own roommate requests."
  on roommate_requests for update using (auth.uid() = user_id);

drop policy if exists "Users can delete their own roommate requests." on roommate_requests;
create policy "Users can delete their own roommate requests."
  on roommate_requests for delete using (auth.uid() = user_id);

drop policy if exists "Admins can manage all roommate requests." on roommate_requests;
create policy "Admins can manage all roommate requests."
  on roommate_requests for all using (
    exists (select 1 from public.profiles where id = auth.uid() and is_admin = true)
  );


-- ############################################################################
-- 8. KITCHEN CHEFS TABLE
-- ############################################################################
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
  delivery_fee integer not null default 300,
  is_open_now boolean not null default true,
  specialty text not null default 'Jollof & Grills',
  bio text not null default '',
  created_at timestamptz not null default now()
);

alter table public.kitchen_chefs enable row level security;

drop policy if exists "Kitchen chefs are viewable by everyone." on kitchen_chefs;
create policy "Kitchen chefs are viewable by everyone."
  on kitchen_chefs for select using (true);

drop policy if exists "Admins can manage kitchen chefs." on kitchen_chefs;
create policy "Admins can manage kitchen chefs."
  on kitchen_chefs for all using (
    exists (select 1 from public.profiles where id = auth.uid() and is_admin = true)
  );


-- ############################################################################
-- 9. FOOD ITEMS TABLE
-- ############################################################################
create table if not exists public.food_items (
  id uuid primary key default gen_random_uuid(),
  kitchen_id uuid not null references public.kitchen_chefs(id) on delete cascade,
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
  created_at timestamptz not null default now()
);

alter table public.food_items enable row level security;

drop policy if exists "Food items are viewable by everyone." on food_items;
create policy "Food items are viewable by everyone."
  on food_items for select using (true);

drop policy if exists "Admins can manage food items." on food_items;
create policy "Admins can manage food items."
  on food_items for all using (
    exists (select 1 from public.profiles where id = auth.uid() and is_admin = true)
  );


-- ############################################################################
-- 10. COLLECTIONS TABLE (User Saved Folders)
-- ############################################################################
create table if not exists public.collections (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  name text not null,
  color_index integer not null default 0,
  icon_name text not null default 'folder',
  created_at timestamptz not null default now()
);

alter table public.collections enable row level security;

drop policy if exists "Users can view their own collections." on collections;
create policy "Users can view their own collections."
  on collections for select using (auth.uid() = user_id);

drop policy if exists "Users can create their own collections." on collections;
create policy "Users can create their own collections."
  on collections for insert with check (auth.uid() = user_id);

drop policy if exists "Users can update their own collections." on collections;
create policy "Users can update their own collections."
  on collections for update using (auth.uid() = user_id);

drop policy if exists "Users can delete their own collections." on collections;
create policy "Users can delete their own collections."
  on collections for delete using (auth.uid() = user_id);


-- ############################################################################
-- 11. USER ACHIEVEMENTS TABLE (Gamification Badges)
-- ############################################################################
create table if not exists public.user_achievements (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  badge_id text not null,
  awarded_at timestamptz not null default now(),
  unique(user_id, badge_id)
);

alter table public.user_achievements enable row level security;

drop policy if exists "Achievements are viewable by everyone." on user_achievements;
create policy "Achievements are viewable by everyone."
  on user_achievements for select using (true);

drop policy if exists "System can insert achievements." on user_achievements;
create policy "System can insert achievements."
  on user_achievements for insert with check (auth.uid() = user_id);

drop policy if exists "Admins can manage achievements." on user_achievements;
create policy "Admins can manage achievements."
  on user_achievements for all using (
    exists (select 1 from public.profiles where id = auth.uid() and is_admin = true)
  );


-- ############################################################################
-- PROFILE EXTENSIONS (add columns if missing)
-- ############################################################################
do $$
begin
  if not exists (select 1 from information_schema.columns where table_name='profiles' and column_name='avatar_url') then
    alter table public.profiles add column avatar_url text;
  end if;
  if not exists (select 1 from information_schema.columns where table_name='profiles' and column_name='bio') then
    alter table public.profiles add column bio text;
  end if;
  if not exists (select 1 from information_schema.columns where table_name='profiles' and column_name='phone') then
    alter table public.profiles add column phone text;
  end if;
  if not exists (select 1 from information_schema.columns where table_name='profiles' and column_name='department') then
    alter table public.profiles add column department text;
  end if;
  if not exists (select 1 from information_schema.columns where table_name='profiles' and column_name='faculty') then
    alter table public.profiles add column faculty text;
  end if;
  if not exists (select 1 from information_schema.columns where table_name='profiles' and column_name='level') then
    alter table public.profiles add column level text;
  end if;
  if not exists (select 1 from information_schema.columns where table_name='profiles' and column_name='fcm_token') then
    alter table public.profiles add column fcm_token text;
  end if;
  if not exists (select 1 from information_schema.columns where table_name='profiles' and column_name='is_suspended') then
    alter table public.profiles add column is_suspended boolean default false;
  end if;
end $$;


-- ############################################################################
-- MISSING DELETE POLICIES FOR EXISTING TABLES
-- ############################################################################

-- Listings: owner delete + admin delete
drop policy if exists "Users can delete their own listings." on listings;
create policy "Users can delete their own listings."
  on listings for delete using (auth.uid() = owner_id);

drop policy if exists "Admins can delete listings." on listings;
create policy "Admins can delete listings."
  on listings for delete using (
    exists (select 1 from public.profiles where id = auth.uid() and is_admin = true)
  );

-- Marketplace: owner delete + admin delete
drop policy if exists "Users can delete their own marketplace listings." on marketplace_listings;
create policy "Users can delete their own marketplace listings."
  on marketplace_listings for delete using (auth.uid() = seller_id);

drop policy if exists "Admins can delete marketplace listings." on marketplace_listings;
create policy "Admins can delete marketplace listings."
  on marketplace_listings for delete using (
    exists (select 1 from public.profiles where id = auth.uid() and is_admin = true)
  );

-- Conversations: participant delete
drop policy if exists "Users can delete their conversations." on conversations;
create policy "Users can delete their conversations."
  on conversations for delete using (auth.uid() = participant_1 or auth.uid() = participant_2);


-- ############################################################################
-- DONE! All 11 tables + RLS + RPCs + Realtime ready.
-- ############################################################################
