-- ==============================================================================
-- FIX F5 — Prevent Vertical Privilege Escalation
-- Migration: 20260002_fix_role_escalation.sql
--
-- Changes:
--   1. Creates public.is_super_admin() helper with SECURITY DEFINER + search_path
--   2. Updates protect_profile_roles trigger to require is_super_admin() for
--      any role promotion TO 'admin', 'super_admin', or 'moderator'
--      (builds on the F2 migration version of the trigger)
-- ==============================================================================

-- Step 1: Create the is_super_admin() guard function
CREATE OR REPLACE FUNCTION public.is_super_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND role = 'super_admin'
  );
$$;

-- Step 2: Amend protect_profile_roles to require super_admin for role promotions
-- to privileged roles, while still allowing admins to demote / change non-escalating roles.
CREATE OR REPLACE FUNCTION public.protect_profile_roles()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Direct SQL Editor sessions (postgres role) and service_role API keys bypass this trigger
  IF current_user IN ('postgres', 'supabase_admin') OR auth.role() = 'service_role' THEN
    RETURN NEW;
  END IF;

  -- On INSERT: standard users can never assign themselves administrative roles,
  -- admin flags, or verified/is_verified status
  IF TG_OP = 'INSERT' THEN
    IF (
      (NEW.is_admin IS TRUE)
      OR (NEW.role IN ('admin', 'super_admin', 'moderator'))
      OR (NEW.is_verified IS TRUE)
      OR (NEW.verification_status IS NOT NULL AND NEW.verification_status != 'unverified')
    ) THEN
      IF NOT public.is_admin() THEN
        RAISE EXCEPTION 'Security Violation: Cannot self-assign administrative roles or verified status on registration.';
      END IF;
    END IF;
  END IF;

  -- On UPDATE
  IF TG_OP = 'UPDATE' THEN

    -- Guard role changes: escalation to privileged roles requires super_admin
    IF (NEW.role IS DISTINCT FROM OLD.role AND NEW.role IN ('admin', 'super_admin', 'moderator')) THEN
      IF NOT public.is_super_admin() THEN
        RAISE EXCEPTION 'Security Violation: Only super admins can promote users to admin, super_admin, or moderator roles.';
      END IF;
    END IF;

    -- Guard is_admin flag changes — requires at minimum admin
    IF (NEW.is_admin IS DISTINCT FROM OLD.is_admin) THEN
      IF NOT public.is_admin() THEN
        RAISE EXCEPTION 'Security Violation: Only existing platform administrators can modify the is_admin flag.';
      END IF;
    END IF;

    -- Guard is_verified boolean — only admins can change
    IF (NEW.is_verified IS DISTINCT FROM OLD.is_verified) THEN
      IF NOT public.is_admin() THEN
        RAISE EXCEPTION 'Security Violation: Only administrators can change the is_verified flag.';
      END IF;
    END IF;

    -- Guard verification_status — only admins can change
    IF (NEW.verification_status IS DISTINCT FROM OLD.verification_status) THEN
      IF NOT public.is_admin() THEN
        RAISE EXCEPTION 'Security Violation: Only administrators can change verification_status.';
      END IF;
    END IF;

  END IF;

  RETURN NEW;
END;
$$;

-- Re-attach trigger (idempotent)
DROP TRIGGER IF EXISTS trg_protect_profile_roles ON public.profiles;
CREATE TRIGGER trg_protect_profile_roles
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.protect_profile_roles();
