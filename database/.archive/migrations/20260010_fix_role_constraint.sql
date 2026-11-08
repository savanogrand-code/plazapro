-- ==============================================================================
-- FIX F20 — Unify Role Constraints on public.profiles
-- Migration: 20260010_fix_role_constraint.sql
--
-- Harmonizes conflicting role check constraints from various migrations that
-- accidentally dropped 'super_admin' or 'moderator'.
-- ==============================================================================

-- 1. Drop old / conflicting check constraints
ALTER TABLE public.profiles
  DROP CONSTRAINT IF EXISTS profiles_role_check,
  DROP CONSTRAINT IF EXISTS profiles_role_check1,
  DROP CONSTRAINT IF EXISTS check_valid_role,
  DROP CONSTRAINT IF EXISTS valid_user_role;

-- 2. Add canonical constraint with all legitimate roles
ALTER TABLE public.profiles
  ADD CONSTRAINT profiles_role_check
  CHECK (role IN ('user', 'vendor', 'moderator', 'admin', 'super_admin'));

-- 3. Ensure role defaults to 'user' and is not null
ALTER TABLE public.profiles
  ALTER COLUMN role SET DEFAULT 'user',
  ALTER COLUMN role SET NOT NULL;
