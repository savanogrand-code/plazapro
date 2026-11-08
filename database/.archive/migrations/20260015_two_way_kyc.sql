-- ==============================================================================
-- FIX F34 — Two-Way KYC Admin Status Management Function
-- Migration: 20260015_two_way_kyc.sql
--
-- Enables staff/admins to approve, reject, or revoke/reset KYC verification.
-- Records all status transitions in the admin_audit_logs table.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.admin_set_kyc_status(
  target_user_id UUID,
  new_status TEXT,  -- 'approved', 'rejected', 'pending', 'unverified'
  reason TEXT DEFAULT NULL
)
RETURNS VOID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_is_verified BOOLEAN;
  v_old_status TEXT;
BEGIN
  -- Strict permission check: only admin or super_admin
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Access denied: Administrator privileges required to change KYC verification status.';
  END IF;

  IF new_status NOT IN ('approved', 'rejected', 'pending', 'unverified') THEN
    RAISE EXCEPTION 'Invalid status. Permitted values: approved, rejected, pending, unverified.';
  END IF;

  v_is_verified := (new_status = 'approved');

  -- Capture previous status for audit log
  SELECT verification_status INTO v_old_status
  FROM public.profiles
  WHERE id = target_user_id;

  -- Update profiles table
  UPDATE public.profiles
  SET
    verification_status = new_status,
    is_verified = v_is_verified,
    updated_at = NOW()
  WHERE id = target_user_id;

  -- Update user_kyc table if it exists
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'user_kyc') THEN
    UPDATE public.user_kyc
    SET
      updated_at = NOW()
    WHERE user_id = target_user_id;
  END IF;

  -- Record audit log entry
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'admin_audit_logs') THEN
    INSERT INTO public.admin_audit_logs (
      admin_id,
      action,
      target_user_id,
      details,
      created_at
    ) VALUES (
      auth.uid(),
      'kyc_status_transition',
      target_user_id,
      jsonb_build_object(
        'old_status', v_old_status,
        'new_status', new_status,
        'reason', reason
      ),
      NOW()
    );
  END IF;
END;
$$;
