-- ============================================================================
-- PLAZA PRO — SPRINT 2: MONETIZATION & PAYMENTS MIGRATION
-- ============================================================================
-- Idempotent script for Paystack payments, listing promotions & paid ticketing.
-- ============================================================================

-- 1. Create Payments Table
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

-- 2. Add Monetization Columns to Listings (Housing)
alter table public.listings
  add column if not exists is_featured boolean not null default false,
  add column if not exists featured_until timestamptz,
  add column if not exists bumped_at timestamptz;

-- 3. Add Monetization Columns to Marketplace Listings
alter table public.marketplace_listings
  add column if not exists is_featured boolean not null default false,
  add column if not exists featured_until timestamptz,
  add column if not exists bumped_at timestamptz;

-- 4. Add Payment Columns to Event Tickets
alter table public.event_tickets
  add column if not exists payment_reference text,
  add column if not exists is_paid boolean not null default false,
  add column if not exists payment_method text default 'free_rsvp';

-- 5. Add Payments Table to Realtime Replication
do $$ begin
  execute 'alter publication supabase_realtime add table public.payments';
exception when others then null; end $$;
