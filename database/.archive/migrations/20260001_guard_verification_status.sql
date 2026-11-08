-- ==============================================================================
-- FIX F2 — Guard verification_status and is_verified in protect_profile_roles
-- Migration: 20260001_guard_verification_status.sql
--
-- Changes from previous version:
--   1. Guards verification_status column — only admins can change it
--   2. Guards is_verified boolean — only admins can change it
--   3. Adds SET search_path = public to prevent search_path injection
--   4. Keeps all existing role-change guards intact
-- ==============================================================================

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

  -- On UPDATE: standard users cannot elevate their role, admin status,
  -- verification flag, or verification_status
  IF TG_OP = 'UPDATE' THEN
    -- Guard role changes to privileged roles
    IF (NEW.role IS DISTINCT FROM OLD.role AND NEW.role IN ('admin', 'super_admin', 'moderator')) THEN
      IF NOT public.is_admin() THEN
        RAISE EXCEPTION 'Security Violation: Only existing platform administrators can assign administrative roles.';
      END IF;
    END IF;

    -- Guard is_admin flag changes
    IF (NEW.is_admin IS DISTINCT FROM OLD.is_admin) THEN
      IF NOT public.is_admin() THEN
        RAISE EXCEPTION 'Security Violation: Only existing platform administrators can modify the is_admin flag.';
      END IF;
    END IF;

    -- Guard is_verified boolean changes
    IF (NEW.is_verified IS DISTINCT FROM OLD.is_verified) THEN
      IF NOT public.is_admin() THEN
        RAISE EXCEPTION 'Security Violation: Only administrators can change the is_verified flag.';
      END IF;
    END IF;

    -- Guard verification_status column changes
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
