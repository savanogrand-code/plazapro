-- ============================================================================
-- PLAZA PRO V2 REFINEMENT MIGRATION
-- Adds username, username_last_changed_at, campus_points, role constraint update,
-- category normalizations, and safety triggers.
-- ============================================================================

-- 1. Add new fields to public.profiles if they do not exist
alter table public.profiles add column if not exists username text unique;
alter table public.profiles add column if not exists username_last_changed_at timestamptz;
alter table public.profiles add column if not exists campus_points integer not null default 0;

-- 2. Update role constraint to strictly allow student, landlord, guest, admin (and keep legacy both)
do $$
begin
  alter table public.profiles drop constraint if exists profiles_role_check;
  alter table public.profiles add constraint profiles_role_check 
    check (role in ('student', 'landlord', 'guest', 'admin', 'both'));
exception
  when others then null;
end $$;

-- 3. Housing Category Normalization
update public.listings 
set category = 'apartment' 
where category in ('two_bedroom', 'three_bedroom');

update public.listings 
set category = 'shared_space' 
where category = 'shared';

-- 4. Marketplace Category Normalization
update public.marketplace_listings 
set category = 'home_appliances' 
where category = 'appliances';

-- 5. Trigger for Immutable Profile Fields (Full Name & Role) + 30-Day Username Cooldown
create or replace function public.enforce_profile_immutability()
returns trigger as $$
begin
  -- Non-admins cannot edit full_name once established
  if old.full_name is not null and new.full_name is distinct from old.full_name and old.is_admin is not true then
    new.full_name := old.full_name;
  end if;

  -- Non-admins cannot edit role once established
  if old.role is not null and new.role is distinct from old.role and old.is_admin is not true then
    new.role := old.role;
  end if;

  -- 30-Day Username Change Cooldown check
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

-- 6. Trigger to award Campus Points on KYC Verification (+50 pts)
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

-- 7. Provision Dedicated 'academic-docs' Public Storage Bucket
insert into storage.buckets (id, name, public)
values ('academic-docs', 'academic-docs', true)
on conflict (id) do nothing;

drop policy if exists "Academic docs are publicly accessible." on storage.objects;
create policy "Academic docs are publicly accessible."
  on storage.objects for select
  using ( bucket_id = 'academic-docs' );

drop policy if exists "Authenticated users can upload academic materials." on storage.objects;
create policy "Authenticated users can upload academic materials."
  on storage.objects for insert
  with check ( bucket_id = 'academic-docs' and auth.role() = 'authenticated' );
