-- ############################################################################
-- PLAZA CAMPUS SUPER-APP: ADMIN SUITE & PAYSTACK MONITORING MIGRATION
-- Tables: admin_audit_logs, transactions, campus_ambassadors, admin_invitations
-- Operating Entity: BT-LINKS CYBER VENTURES (BN: 8626419 | TIN: 33363106-0001)
-- ############################################################################

-- 1. Admin Audit Logs
create table if not exists public.admin_audit_logs (
  id uuid primary key default gen_random_uuid(),
  admin_id uuid references public.profiles(id) on delete set null,
  admin_name text not null,
  action text not null,
  target text not null,
  details text,
  category text not null default 'general',
  campus_id text references public.campuses(id) on delete set default default 'fulafia',
  created_at timestamptz not null default now()
);

alter table public.admin_audit_logs add column if not exists details text;
alter table public.admin_audit_logs add column if not exists campus_id text references public.campuses(id) on delete set default default 'fulafia';

alter table public.admin_audit_logs enable row level security;

create index if not exists idx_admin_audit_logs_campus on public.admin_audit_logs(campus_id);
create index if not exists idx_admin_audit_logs_created_at on public.admin_audit_logs(created_at desc);

drop policy if exists "Admins can view audit logs" on public.admin_audit_logs;
create policy "Admins can view audit logs" on public.admin_audit_logs
  for select using (
    exists (
      select 1 from public.profiles
      where profiles.id = auth.uid()
        and profiles.role in ('admin', 'super_admin', 'moderator')
    )
  );

drop policy if exists "Staff can insert audit logs" on public.admin_audit_logs;
create policy "Staff can insert audit logs" on public.admin_audit_logs
  for insert with check (
    exists (
      select 1 from public.profiles
      where profiles.id = auth.uid()
        and profiles.role in ('admin', 'super_admin', 'moderator')
    )
  );

-- 2. Transactions & Paystack Ledger
create table if not exists public.transactions (
  id text primary key,
  amount numeric not null check (amount >= 0),
  currency text not null default 'NGN',
  status text not null default 'pending' check (status in ('success', 'pending', 'failed', 'reversed', 'abandoned')),
  type text not null check (type in ('escrow_hold', 'escrow_release', 'escrow_refund', 'listing_boost', 'ambassador_payout', 'food_order', 'event_ticket')),
  buyer_id uuid references public.profiles(id) on delete set null,
  buyer_name text,
  seller_id uuid references public.profiles(id) on delete set null,
  seller_name text,
  reference text unique not null,
  channel text not null default 'card',
  metadata jsonb not null default '{}'::jsonb,
  campus_id text references public.campuses(id) on delete set default default 'fulafia',
  created_at timestamptz not null default now()
);

alter table public.transactions enable row level security;

create index if not exists idx_transactions_status on public.transactions(status);
create index if not exists idx_transactions_created_at on public.transactions(created_at desc);
create index if not exists idx_transactions_buyer on public.transactions(buyer_id);
create index if not exists idx_transactions_seller on public.transactions(seller_id);

drop policy if exists "Admins can view all transactions" on public.transactions;
create policy "Admins can view all transactions" on public.transactions
  for all using (
    exists (
      select 1 from public.profiles
      where profiles.id = auth.uid()
        and profiles.role in ('admin', 'super_admin')
    )
  );

drop policy if exists "Users can view own transactions" on public.transactions;
create policy "Users can view own transactions" on public.transactions
  for select using (
    auth.uid() = buyer_id or auth.uid() = seller_id
  );

do $$ begin
  execute 'alter publication supabase_realtime add table public.transactions';
exception when others then null; end $$;

-- 3. Campus Ambassadors Program
create table if not exists public.campus_ambassadors (
  id uuid primary key default gen_random_uuid(),
  user_id uuid unique not null references public.profiles(id) on delete cascade,
  campus_id text not null references public.campuses(id) on delete cascade default 'fulafia',
  referral_code text unique not null,
  commission_rate numeric not null default 0.10 check (commission_rate >= 0 and commission_rate <= 1.0),
  total_referrals integer not null default 0,
  total_earnings numeric not null default 0 check (total_earnings >= 0),
  pending_payout numeric not null default 0 check (pending_payout >= 0),
  status text not null default 'active' check (status in ('active', 'suspended', 'revoked')),
  created_at timestamptz not null default now()
);

alter table public.campus_ambassadors enable row level security;

create index if not exists idx_ambassadors_campus on public.campus_ambassadors(campus_id);
create index if not exists idx_ambassadors_code on public.campus_ambassadors(referral_code);

drop policy if exists "Staff can manage ambassadors" on public.campus_ambassadors;
create policy "Staff can manage ambassadors" on public.campus_ambassadors
  for all using (
    exists (
      select 1 from public.profiles
      where profiles.id = auth.uid()
        and profiles.role in ('admin', 'super_admin')
    )
  );

drop policy if exists "Ambassadors can view own stats" on public.campus_ambassadors;
create policy "Ambassadors can view own stats" on public.campus_ambassadors
  for select using (
    auth.uid() = user_id
  );

-- 4. Admin Invitations
create table if not exists public.admin_invitations (
  id uuid primary key default gen_random_uuid(),
  email text not null,
  role text not null check (role in ('admin', 'moderator')),
  invited_by uuid references public.profiles(id) on delete set null,
  token text unique not null,
  status text not null default 'pending' check (status in ('pending', 'accepted', 'expired', 'revoked')),
  expires_at timestamptz not null default (now() + interval '7 days'),
  created_at timestamptz not null default now()
);

alter table public.admin_invitations enable row level security;

drop policy if exists "Super Admins can manage invitations" on public.admin_invitations;
create policy "Super Admins can manage invitations" on public.admin_invitations
  for all using (
    exists (
      select 1 from public.profiles
      where profiles.id = auth.uid()
        and profiles.role = 'super_admin'
    )
  );
