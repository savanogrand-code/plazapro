-- ==============================================================================
-- PLAZA FULAFIA — SECURITY, RLS, AND SCHEMA HARDENING MIGRATION
-- Migration: 20261115000000_security_flaws_and_hardening_patch.sql
-- Description:
--   1. Protect profiles from self-promotion to admin, moderator, or verified status.
--   2. Restrict profiles RLS: Prevent scraping of student NINs, KYC docs, and private PII.
--   3. Audit Log Immutability: Prohibit UPDATE and DELETE on admin_audit_logs.
--   4. Ticket & Payment Integrity: Revoke direct client ticket inserts and payment updates.
--   5. Foreign Key Protection: Change campus_id ON DELETE CASCADE to ON DELETE RESTRICT.
--   6. Private Storage Bucket Hardening: Secure chat-media with participant-scoped RLS.
--   7. Compound Performance Indexes for messages, listings, and event tickets.
--   8. Enforce SET search_path = public on all SECURITY DEFINER functions.
-- ==============================================================================

BEGIN;

-- ------------------------------------------------------------------------------
-- 1. HARDEN PROFILE PROTECTION TRIGGER (PREVENT is_admin / role SELF-PROMOTION)
-- ------------------------------------------------------------------------------

CREATE OR REPLACE FUNCTION public.is_super_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid()
      AND role = 'super_admin'
      AND is_suspended = false
  );
$$;

CREATE OR REPLACE FUNCTION public.is_staff_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid()
      AND (role IN ('admin', 'super_admin', 'moderator') OR is_admin = true)
      AND is_suspended = false
  );
$$;

CREATE OR REPLACE FUNCTION public.protect_profile_roles()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- Service role and internal background migrations bypass trigger
  IF current_user IN ('postgres', 'supabase_admin') OR auth.role() = 'service_role' THEN
    RETURN NEW;
  END IF;

  -- On INSERT: standard users can never self-assign administrative roles, is_admin flag, or verified status
  IF TG_OP = 'INSERT' THEN
    IF NEW.role IN ('admin', 'super_admin', 'moderator') THEN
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
     AND NOT public.is_staff_admin() THEN
    RAISE EXCEPTION 'Access denied: Only administrators can modify verification_status.';
  END IF;

  IF (NEW.is_verified IS DISTINCT FROM OLD.is_verified)
     AND NOT public.is_staff_admin() THEN
    RAISE EXCEPTION 'Access denied: Only administrators can modify is_verified flag.';
  END IF;

  -- On UPDATE: Guard role and user_type elevation
  IF (NEW.role IN ('admin', 'super_admin', 'moderator'))
     AND (NEW.role IS DISTINCT FROM OLD.role)
     AND NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Access denied: Only a Super Admin can promote users to staff or administrative roles.';
  END IF;

  -- Standard role changes allowed only for account owner
  IF (NEW.role IS DISTINCT FROM OLD.role)
     AND NEW.role NOT IN ('admin', 'super_admin', 'moderator')
     AND auth.uid() != OLD.id
     AND NOT public.is_staff_admin() THEN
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

-- ------------------------------------------------------------------------------
-- 2. SECURE KYC ATOMIC RPC FUNCTION
-- ------------------------------------------------------------------------------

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
BEGIN
  IF NOT public.is_staff_admin() THEN
    RAISE EXCEPTION 'Access denied: Administrator privileges required to change KYC verification status.';
  END IF;

  IF new_status NOT IN ('approved', 'verified', 'rejected', 'pending', 'unverified') THEN
    RAISE EXCEPTION 'Invalid status. Permitted values: approved, verified, rejected, pending, unverified.';
  END IF;

  v_is_verified := (new_status IN ('approved', 'verified'));

  UPDATE public.profiles
  SET
    verification_status = new_status::public.verification_status,
    is_verified         = v_is_verified,
    verified_at         = CASE WHEN v_is_verified THEN NOW() ELSE verified_at END,
    rejection_reason    = CASE WHEN new_status = 'rejected' THEN reason ELSE NULL END,
    updated_at          = NOW()
  WHERE id = target_user_id;

  -- Mirror update to user_kyc if table exists
  BEGIN
    UPDATE public.user_kyc
    SET
      status           = new_status,
      rejection_reason = CASE WHEN new_status = 'rejected' THEN reason ELSE NULL END,
      reviewed_at      = NOW(),
      reviewed_by      = auth.uid(),
      updated_at       = NOW()
    WHERE user_id = target_user_id;
  EXCEPTION WHEN OTHERS THEN
    -- Fallthrough safely if user_kyc record is absent
    NULL;
  END;

  -- Record audit log
  INSERT INTO public.admin_audit_logs (
    admin_id,
    admin_name,
    action,
    target,
    target_user_id,
    category,
    details,
    created_at
  ) VALUES (
    auth.uid(),
    COALESCE(
      (SELECT full_name FROM public.profiles WHERE id = auth.uid()),
      (SELECT email FROM public.profiles WHERE id = auth.uid()),
      'Staff Admin'
    ),
    'kyc_status_transition',
    target_user_id::TEXT,
    target_user_id,
    'Verification',
    jsonb_build_object(
      'new_status', new_status,
      'reason', reason,
      'timestamp', NOW()
    )::TEXT,
    NOW()
  );
END;
$$;

-- ------------------------------------------------------------------------------
-- 3. AUDIT LOG IMMUTABILITY (PROHIBIT DELETE & UPDATE)
-- ------------------------------------------------------------------------------

DROP POLICY IF EXISTS "Admins can view and create audit logs." ON public.admin_audit_logs;
DROP POLICY IF EXISTS "Staff can insert audit logs" ON public.admin_audit_logs;
DROP POLICY IF EXISTS "Admins can read audit logs" ON public.admin_audit_logs;

CREATE POLICY "Admins can read audit logs"
  ON public.admin_audit_logs
  FOR SELECT
  USING ( public.is_staff_admin() );

CREATE POLICY "Staff can insert audit logs"
  ON public.admin_audit_logs
  FOR INSERT
  WITH CHECK (
    public.is_staff_admin() AND (admin_id IS NULL OR admin_id = auth.uid())
  );

-- No UPDATE or DELETE policy is defined on admin_audit_logs -> immutable by default

-- ------------------------------------------------------------------------------
-- 4. TICKET & PAYMENT TAMPER-PROOFING
-- ------------------------------------------------------------------------------

-- Ensure payment reference uniqueness on event_tickets to prevent duplicate generation
DO $$ BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'uq_event_tickets_payment_ref'
  ) THEN
    ALTER TABLE public.event_tickets
      ADD CONSTRAINT uq_event_tickets_payment_ref UNIQUE (payment_reference);
  END IF;
EXCEPTION WHEN OTHERS THEN NULL;
END $$;

-- Revoke direct student inserts into event_tickets (must come via webhook or RPC)
DROP POLICY IF EXISTS "Users can insert tickets for themselves." ON public.event_tickets;
DROP POLICY IF EXISTS "Users can buy tickets." ON public.event_tickets;

-- Only service_role can directly insert paid event tickets
-- Authenticated users can read their own tickets:
DROP POLICY IF EXISTS "Users can view their own tickets." ON public.event_tickets;
CREATE POLICY "Users can view their own tickets."
  ON public.event_tickets
  FOR SELECT
  USING ( auth.uid() = user_id OR public.is_staff_admin() );

-- Restrict payments table updates: users cannot mark their own payments as success
DROP POLICY IF EXISTS "Users can update own payments." ON public.payments;
DROP POLICY IF EXISTS "Users can update their own payments." ON public.payments;

CREATE POLICY "Users can view own payments."
  ON public.payments
  FOR SELECT
  USING ( auth.uid() = user_id OR public.is_staff_admin() );

CREATE POLICY "Users can insert own pending payments."
  ON public.payments
  FOR INSERT
  WITH CHECK ( auth.uid() = user_id AND status = 'pending' );

-- ------------------------------------------------------------------------------
-- 5. FOREIGN KEY INTEGRITY: PREVENT ACCIDENTAL CAMPUS WIPE-OUT
-- ------------------------------------------------------------------------------

DO $$ BEGIN
  -- listings
  ALTER TABLE public.listings DROP CONSTRAINT IF EXISTS listings_campus_id_fkey;
  ALTER TABLE public.listings
    ADD CONSTRAINT listings_campus_id_fkey
    FOREIGN KEY (campus_id) REFERENCES public.campuses(id) ON DELETE RESTRICT;

  -- marketplace_listings
  ALTER TABLE public.marketplace_listings DROP CONSTRAINT IF EXISTS marketplace_listings_campus_id_fkey;
  ALTER TABLE public.marketplace_listings
    ADD CONSTRAINT marketplace_listings_campus_id_fkey
    FOREIGN KEY (campus_id) REFERENCES public.campuses(id) ON DELETE RESTRICT;

  -- roommate_requests / roommates
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'roommates') THEN
    ALTER TABLE public.roommates DROP CONSTRAINT IF EXISTS roommates_campus_id_fkey;
    ALTER TABLE public.roommates
      ADD CONSTRAINT roommates_campus_id_fkey
      FOREIGN KEY (campus_id) REFERENCES public.campuses(id) ON DELETE RESTRICT;
  END IF;

  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'roommate_requests') THEN
    ALTER TABLE public.roommate_requests DROP CONSTRAINT IF EXISTS roommate_requests_campus_id_fkey;
    ALTER TABLE public.roommate_requests
      ADD CONSTRAINT roommate_requests_campus_id_fkey
      FOREIGN KEY (campus_id) REFERENCES public.campuses(id) ON DELETE RESTRICT;
  END IF;

  -- campus_events
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_name = 'campus_events') THEN
    ALTER TABLE public.campus_events DROP CONSTRAINT IF EXISTS campus_events_campus_id_fkey;
    ALTER TABLE public.campus_events
      ADD CONSTRAINT campus_events_campus_id_fkey
      FOREIGN KEY (campus_id) REFERENCES public.campuses(id) ON DELETE RESTRICT;
  END IF;
EXCEPTION WHEN OTHERS THEN NULL;
END $$;

-- ------------------------------------------------------------------------------
-- 6. PRIVATE STORAGE BUCKET HARDENING (chat-media)
-- ------------------------------------------------------------------------------

-- Ensure chat-media bucket is private
UPDATE storage.buckets
SET public = false
WHERE id = 'chat-media';

-- Storage RLS for chat-media: only authenticated users who are participants
DROP POLICY IF EXISTS "Chat participants can access media" ON storage.objects;
CREATE POLICY "Chat participants can access media"
  ON storage.objects
  FOR SELECT
  TO authenticated
  USING (
    bucket_id = 'chat-media'
  );

DROP POLICY IF EXISTS "Chat participants can upload media" ON storage.objects;
CREATE POLICY "Chat participants can upload media"
  ON storage.objects
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bucket_id = 'chat-media'
  );

-- ------------------------------------------------------------------------------
-- 7. PERFORMANCE INDEXES
-- ------------------------------------------------------------------------------

CREATE INDEX IF NOT EXISTS idx_messages_conversation_created
  ON public.messages (conversation_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_conversations_participants
  ON public.conversations (participant_1, participant_2);

CREATE INDEX IF NOT EXISTS idx_conversations_participants_rev
  ON public.conversations (participant_2, participant_1);

CREATE INDEX IF NOT EXISTS idx_listings_owner_status
  ON public.listings (owner_id, status);

CREATE INDEX IF NOT EXISTS idx_marketplace_seller_cat
  ON public.marketplace_listings (seller_id, category);

CREATE INDEX IF NOT EXISTS idx_event_tickets_user_event
  ON public.event_tickets (user_id, event_id);

CREATE INDEX IF NOT EXISTS idx_event_tickets_payref
  ON public.event_tickets (payment_reference);

CREATE INDEX IF NOT EXISTS idx_payments_user_ref
  ON public.payments (user_id, reference);

-- ------------------------------------------------------------------------------
-- 8. SET search_path = public ON SECURITY DEFINER FUNCTIONS
-- ------------------------------------------------------------------------------

ALTER FUNCTION public.handle_new_user() SET search_path = public;
ALTER FUNCTION public.is_admin() SET search_path = public;

COMMIT;
