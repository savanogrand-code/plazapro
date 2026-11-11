-- ==============================================================================
-- PLAZA SUPER-APP — LIVE PATCH: 20261111_security_and_flaws_patch.sql
-- Description: Applies critical security hardening, RLS delete policies, and
--              table check constraint updates to the live Supabase database.
-- Run Order: Paste and execute directly in Supabase SQL Editor.
-- ==============================================================================

BEGIN;

-- 1. HARDEN PROFILE PROTECTION TRIGGER (PREVENT is_admin SELF-PROMOTION)
CREATE OR REPLACE FUNCTION public.protect_profile_roles()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF current_user IN ('postgres', 'supabase_admin') OR auth.role() = 'service_role' THEN
    RETURN NEW;
  END IF;

  -- On INSERT: standard users can never self-assign administrative roles, is_admin flag, or verified status
  IF TG_OP = 'INSERT' THEN
    IF NEW.role IN ('admin', 'super_admin', 'moderator') OR NEW.user_type IN ('admin', 'super_admin', 'moderator') THEN
      RAISE EXCEPTION 'Access denied: Cannot self-assign administrative roles on signup.';
    END IF;
    IF NEW.is_admin = true THEN
      RAISE EXCEPTION 'Access denied: Cannot self-assign administrative status on signup.';
    END IF;
    IF NEW.is_verified = true OR NEW.verification_status IN ('approved', 'verified') THEN
      RAISE EXCEPTION 'Access denied: Verification status must be granted by campus administration.';
    END IF;
    RETURN NEW;
  END IF;

  -- On UPDATE: Guard is_admin flag modification
  IF (NEW.is_admin IS DISTINCT FROM OLD.is_admin)
     AND NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Access denied: Only a Super Admin can modify the is_admin flag.';
  END IF;

  -- On UPDATE: Guard verification_status and is_verified
  IF (NEW.verification_status IS DISTINCT FROM OLD.verification_status)
     AND NOT public.is_admin() THEN
    RAISE EXCEPTION 'Access denied: Only administrators can modify verification_status.';
  END IF;

  IF (NEW.is_verified IS DISTINCT FROM OLD.is_verified)
     AND NOT public.is_admin() THEN
    RAISE EXCEPTION 'Access denied: Only administrators can modify is_verified flag.';
  END IF;

  -- On UPDATE: Guard role and user_type elevation
  IF (NEW.role IN ('admin', 'super_admin', 'moderator') OR NEW.user_type IN ('admin', 'super_admin', 'moderator'))
     AND ((NEW.role IS DISTINCT FROM OLD.role) OR (NEW.user_type IS DISTINCT FROM OLD.user_type))
     AND NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Access denied: Only a Super Admin can promote users to staff or administrative roles.';
  END IF;

  -- Standard role changes allowed for owner
  IF (NEW.role IS DISTINCT FROM OLD.role)
     AND NEW.role NOT IN ('admin', 'super_admin', 'moderator')
     AND auth.uid() != OLD.id
     AND NOT public.is_admin() THEN
    RAISE EXCEPTION 'Access denied: Unauthorized role modification.';
  END IF;

  NEW.updated_at := NOW();
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_profile_roles ON public.profiles;
CREATE TRIGGER trg_protect_profile_roles
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.protect_profile_roles();

-- 2. FIX KYC STATUS ATOMIC RPC FUNCTION
CREATE OR REPLACE FUNCTION public.admin_set_kyc_status(
  target_user_id UUID,
  new_status     TEXT,
  reason         TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_is_verified BOOLEAN;
  v_old_status  TEXT;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Access denied: Administrator privileges required to change KYC verification status.';
  END IF;

  IF new_status NOT IN ('approved', 'verified', 'rejected', 'pending', 'unverified') THEN
    RAISE EXCEPTION 'Invalid status. Permitted values: approved, verified, rejected, pending, unverified.';
  END IF;

  v_is_verified := (new_status IN ('approved', 'verified'));

  SELECT verification_status::text INTO v_old_status
  FROM public.profiles
  WHERE id = target_user_id;

  -- Update profiles table
  UPDATE public.profiles
  SET
    verification_status = new_status,
    is_verified = v_is_verified,
    verified_at = CASE WHEN v_is_verified THEN NOW() ELSE verified_at END,
    rejection_reason = CASE WHEN new_status = 'rejected' THEN reason ELSE NULL END,
    updated_at = NOW()
  WHERE id = target_user_id;

  -- Update user_kyc table if present
  UPDATE public.user_kyc
  SET
    status = new_status,
    rejection_reason = CASE WHEN new_status = 'rejected' THEN reason ELSE NULL END,
    reviewed_at = NOW(),
    reviewed_by = auth.uid(),
    updated_at = NOW()
  WHERE user_id = target_user_id;

  -- Record in audit log if table exists
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'admin_audit_logs') THEN
    INSERT INTO public.admin_audit_logs (
      admin_id,
      action,
      target,
      target_user_id,
      category,
      details,
      created_at
    ) VALUES (
      auth.uid(),
      'kyc_status_transition',
      target_user_id::text,
      target_user_id,
      'Verification',
      jsonb_build_object(
        'old_status', v_old_status,
        'new_status', new_status,
        'is_verified', v_is_verified,
        'reason', reason
      ),
      NOW()
    );
  END IF;
END;
$$;

-- 3. EXPAND TABLE STATUS CHECK CONSTRAINTS
ALTER TABLE public.listings DROP CONSTRAINT IF EXISTS listings_status_check;
ALTER TABLE public.listings ADD CONSTRAINT listings_status_check
  CHECK (status IN ('active', 'pending', 'rented', 'archived', 'rejected', 'delisted'));

ALTER TABLE public.marketplace_listings DROP CONSTRAINT IF EXISTS marketplace_listings_status_check;
ALTER TABLE public.marketplace_listings ADD CONSTRAINT marketplace_listings_status_check
  CHECK (status IN ('active', 'pending', 'sold', 'archived', 'rejected', 'delisted'));

-- 4. ADD MISSING RLS DELETE POLICIES
DROP POLICY IF EXISTS "Organizers and admins delete events" ON public.campus_events;
CREATE POLICY "Organizers and admins delete events"
  ON public.campus_events FOR DELETE
  USING (auth.uid() = organizer_id OR public.is_admin());

DROP POLICY IF EXISTS "Users and admins delete roommate requests" ON public.roommate_requests;
CREATE POLICY "Users and admins delete roommate requests"
  ON public.roommate_requests FOR DELETE
  USING (auth.uid() = user_id OR public.is_admin());

DROP POLICY IF EXISTS "Uploaders and admins delete materials" ON public.academic_materials;
CREATE POLICY "Uploaders and admins delete materials"
  ON public.academic_materials FOR DELETE
  USING (auth.uid() = uploader_id OR public.is_admin());

DROP POLICY IF EXISTS "Providers and admins delete services" ON public.campus_services;
CREATE POLICY "Providers and admins delete services"
  ON public.campus_services FOR DELETE
  USING (auth.uid() = provider_id OR public.is_admin());

-- 5. ADD MISSING AUDIT LOG INSERT POLICY
DROP POLICY IF EXISTS "Admins insert audit logs" ON public.admin_audit_logs;
CREATE POLICY "Admins insert audit logs"
  ON public.admin_audit_logs FOR INSERT
  WITH CHECK (public.is_admin());

COMMIT;
