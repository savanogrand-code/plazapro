-- ============================================================================
-- PLAZA PRO — SPRINT 3: NOTIFICATIONS & REAL-TIME CHAT MIGRATION
-- ============================================================================
-- Idempotent script for in-app notifications and real-time push events.
-- ============================================================================

-- 1. Create Notifications Table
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

-- Index for speedy user notification queries
create index if not exists idx_notifications_user_id_created 
  on public.notifications (user_id, created_at desc);

create index if not exists idx_notifications_user_unread 
  on public.notifications (user_id, is_read) 
  where is_read = false;

alter table public.notifications enable row level security;

-- 2. Row Level Security Policies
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

-- 3. Ensure profiles has notifications_enabled flag
alter table public.profiles
  add column if not exists notifications_enabled boolean not null default true;

-- 4. Enable Realtime Replication for Notifications
do $$ begin
  execute 'alter publication supabase_realtime add table public.notifications';
exception when others then null; end $$;
