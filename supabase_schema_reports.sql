-- ----------------------------------------------------------------------------
-- Update Reports Table
-- ----------------------------------------------------------------------------
-- 1. Drop the old reports table (since we are in dev and want a clean slate for the new schema)
drop table if exists public.reports;

-- 2. Create the new polymorphic reports table
create table public.reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid references public.profiles(id) not null,
  target_id uuid not null, -- can be a user_id, listing_id, or message_id
  target_type text not null check (target_type in ('user', 'listing', 'message')),
  reason text not null, -- Scam/Fraud, Spam, Offensive Content, Harassment, Misleading Info, Other
  description text,
  status text default 'pending', -- pending, reviewed, resolved
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  unique (reporter_id, target_id)
);

alter table public.reports enable row level security;

create policy "Users can insert their own reports."
  on reports for insert
  with check ( auth.uid() = reporter_id );

create policy "Admins can view all reports."
  on reports for select
  using ( exists (select 1 from public.profiles where id = auth.uid() and is_admin = true) );

create policy "Admins can update reports."
  on reports for update
  using ( exists (select 1 from public.profiles where id = auth.uid() and is_admin = true) );

-- ----------------------------------------------------------------------------
-- Blocked Users Table
-- ----------------------------------------------------------------------------
create table public.blocked_users (
  id uuid primary key default gen_random_uuid(),
  blocker_id uuid references public.profiles(id) on delete cascade not null,
  blocked_id uuid references public.profiles(id) on delete cascade not null,
  created_at timestamp with time zone default timezone('utc'::text, now()) not null,
  unique(blocker_id, blocked_id)
);

alter table public.blocked_users enable row level security;

create policy "Users can view their own blocked users."
  on blocked_users for select
  using ( auth.uid() = blocker_id );

create policy "Users can block other users."
  on blocked_users for insert
  with check ( auth.uid() = blocker_id );

create policy "Users can unblock other users."
  on blocked_users for delete
  using ( auth.uid() = blocker_id );
