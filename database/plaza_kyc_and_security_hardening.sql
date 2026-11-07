-- ==============================================================================
-- PLAZA PRO — PRODUCTION HARDENING: KYC ISOLATION, RLS, AND AUDIT TRIGGERS
-- Run in Supabase SQL Editor. Fully idempotent and safe to execute.
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. ISOLATE SENSITIVE KYC & PII DATA INTO DEDICATED TABLE
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.user_kyc (
  user_id UUID PRIMARY KEY REFERENCES public.profiles(id) ON DELETE CASCADE,
  nin_url TEXT,
  student_id_url TEXT,
  selfie_with_id_url TEXT,
  matric_number TEXT,
  property_doc_url TEXT,
  submitted_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()),
  reviewed_at TIMESTAMPTZ,
  reviewed_by UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  rejection_reason TEXT,
  updated_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now())
);

ALTER TABLE public.user_kyc ENABLE ROW LEVEL SECURITY;

-- 1.1 Strict RLS on user_kyc
DROP POLICY IF EXISTS "Users and admins can view own kyc" ON public.user_kyc;
CREATE POLICY "Users and admins can view own kyc"
  ON public.user_kyc
  FOR SELECT
  TO authenticated
  USING (auth.uid() = user_id OR public.is_admin());

DROP POLICY IF EXISTS "Users can insert own kyc" ON public.user_kyc;
CREATE POLICY "Users can insert own kyc"
  ON public.user_kyc
  FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users and admins can update kyc" ON public.user_kyc;
CREATE POLICY "Users and admins can update kyc"
  ON public.user_kyc
  FOR UPDATE
  TO authenticated
  USING (auth.uid() = user_id OR public.is_admin())
  WITH CHECK (auth.uid() = user_id OR public.is_admin());

-- 1.2 Backfill existing KYC records from profiles
INSERT INTO public.user_kyc (user_id, nin_url, student_id_url, selfie_with_id_url, matric_number, property_doc_url)
SELECT id, nin_url, student_id_url, selfie_with_id_url, matric_number, property_doc_url
FROM public.profiles
WHERE nin_url IS NOT NULL 
   OR student_id_url IS NOT NULL 
   OR selfie_with_id_url IS NOT NULL 
   OR matric_number IS NOT NULL 
   OR property_doc_url IS NOT NULL
ON CONFLICT (user_id) DO UPDATE SET
  nin_url = COALESCE(excluded.nin_url, public.user_kyc.nin_url),
  student_id_url = COALESCE(excluded.student_id_url, public.user_kyc.student_id_url),
  selfie_with_id_url = COALESCE(excluded.selfie_with_id_url, public.user_kyc.selfie_with_id_url),
  matric_number = COALESCE(excluded.matric_number, public.user_kyc.matric_number),
  property_doc_url = COALESCE(excluded.property_doc_url, public.user_kyc.property_doc_url);

-- ------------------------------------------------------------------------------
-- 2. HARDEN PROFILE ROLE PRIVILEGE ESCALATION TRIGGER (INSERT + UPDATE)
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.protect_profile_roles()
RETURNS TRIGGER AS $$
BEGIN
  -- Direct SQL Editor sessions (postgres role) and service_role API keys bypass this trigger
  IF current_user IN ('postgres', 'supabase_admin') OR auth.role() = 'service_role' THEN
    RETURN NEW;
  END IF;

  -- On INSERT: standard users can never assign themselves administrative roles or verified status
  IF TG_OP = 'INSERT' THEN
    IF (NEW.is_admin IS TRUE) OR (NEW.role IN ('admin', 'super_admin', 'moderator')) OR (NEW.is_verified IS TRUE) THEN
      IF NOT public.is_admin() THEN
        RAISE EXCEPTION 'Security Violation: Cannot self-assign administrative roles or verified status on registration.';
      END IF;
    END IF;
  END IF;

  -- On UPDATE: standard users cannot elevate their role, admin status, or verification
  IF TG_OP = 'UPDATE' THEN
    IF (
      (NEW.is_admin IS DISTINCT FROM OLD.is_admin) OR 
      (NEW.role IS DISTINCT FROM OLD.role AND NEW.role IN ('admin', 'super_admin', 'moderator')) OR 
      (NEW.is_verified IS DISTINCT FROM OLD.is_verified)
    ) THEN
      IF NOT public.is_admin() THEN
        RAISE EXCEPTION 'Security Violation: Only existing platform administrators can modify administrative privileges, admin roles, or verification status.';
      END IF;
    END IF;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS trg_protect_profile_roles ON public.profiles;
CREATE TRIGGER trg_protect_profile_roles
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.protect_profile_roles();

-- ------------------------------------------------------------------------------
-- 3. HARDEN CONTENT CREATION RLS: ONLY VERIFIED ACCOUNTS CAN POST LISTINGS
-- ------------------------------------------------------------------------------
DROP POLICY IF EXISTS "Users can insert their own listings." ON public.listings;
CREATE POLICY "Users can insert their own listings."
  ON public.listings
  FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = owner_id 
    AND (
      EXISTS (
        SELECT 1 FROM public.profiles
        WHERE id = auth.uid() 
          AND (verification_status = 'verified' OR role IN ('admin', 'super_admin'))
      )
    )
  );

DROP POLICY IF EXISTS "Users can insert their own marketplace listings." ON public.marketplace_listings;
CREATE POLICY "Users can insert their own marketplace listings."
  ON public.marketplace_listings
  FOR INSERT
  TO authenticated
  WITH CHECK (
    auth.uid() = seller_id 
    AND (
      EXISTS (
        SELECT 1 FROM public.profiles
        WHERE id = auth.uid() 
          AND (verification_status = 'verified' OR role IN ('admin', 'super_admin'))
      )
    )
  );

-- ------------------------------------------------------------------------------
-- 4. AUTOMATED POSTGRES TRIGGER FOR IMMUTABLE ADMIN AUDIT LOGS
-- ------------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS public.admin_audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  admin_name TEXT NOT NULL DEFAULT 'Admin',
  action TEXT NOT NULL,
  target TEXT NOT NULL,
  category TEXT NOT NULL DEFAULT 'General',
  created_at TIMESTAMPTZ DEFAULT timezone('utc'::text, now()) NOT NULL
);

ALTER TABLE public.admin_audit_logs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Admins can view audit logs" ON public.admin_audit_logs;
CREATE POLICY "Admins can view audit logs"
  ON public.admin_audit_logs
  FOR SELECT
  TO authenticated
  USING (public.is_admin());

DROP POLICY IF EXISTS "Admins can insert audit logs" ON public.admin_audit_logs;
CREATE POLICY "Admins can insert audit logs"
  ON public.admin_audit_logs
  FOR INSERT
  TO authenticated
  WITH CHECK (public.is_admin());

CREATE OR REPLACE FUNCTION public.log_admin_action_trigger()
RETURNS TRIGGER AS $$
DECLARE
  v_admin_id UUID;
  v_admin_name TEXT;
  v_action TEXT;
  v_target TEXT;
  v_category TEXT;
BEGIN
  v_admin_id := auth.uid();
  IF v_admin_id IS NULL THEN
    RETURN COALESCE(NEW, OLD);
  END IF;

  -- Only record actions performed by staff
  IF NOT public.is_admin() THEN
    RETURN COALESCE(NEW, OLD);
  END IF;

  SELECT full_name INTO v_admin_name FROM public.profiles WHERE id = v_admin_id;
  v_admin_name := COALESCE(v_admin_name, 'Admin Staff');

  IF TG_TABLE_NAME = 'profiles' THEN
    v_category := 'User';
    IF NEW.is_suspended IS DISTINCT FROM OLD.is_suspended THEN
      v_action := CASE WHEN NEW.is_suspended THEN 'Suspended User' ELSE 'Unbanned User' END;
    ELSIF NEW.verification_status IS DISTINCT FROM OLD.verification_status THEN
      v_category := 'Verification';
      v_action := 'Verification set to ' || NEW.verification_status;
    ELSE
      v_action := 'Updated Profile Details';
    END IF;
    v_target := 'User ID: ' || NEW.id::text;

  ELSIF TG_TABLE_NAME = 'listings' THEN
    v_category := 'Content';
    v_action := TG_OP || ' Housing Listing';
    v_target := 'Housing: ' || COALESCE(NEW.title, OLD.title, (COALESCE(NEW.id, OLD.id))::text);

  ELSIF TG_TABLE_NAME = 'marketplace_listings' THEN
    v_category := 'Content';
    v_action := TG_OP || ' Market Item';
    v_target := 'Marketplace: ' || COALESCE(NEW.title, OLD.title, (COALESCE(NEW.id, OLD.id))::text);
  END IF;

  INSERT INTO public.admin_audit_logs (admin_id, admin_name, action, target, category, created_at)
  VALUES (v_admin_id, v_admin_name, v_action, v_target, v_category, timezone('utc'::text, now()));

  RETURN COALESCE(NEW, OLD);
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS trg_audit_profiles ON public.profiles;
CREATE TRIGGER trg_audit_profiles
  AFTER UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.log_admin_action_trigger();

DROP TRIGGER IF EXISTS trg_audit_listings ON public.listings;
CREATE TRIGGER trg_audit_listings
  AFTER UPDATE OR DELETE ON public.listings
  FOR EACH ROW EXECUTE FUNCTION public.log_admin_action_trigger();

DROP TRIGGER IF EXISTS trg_audit_marketplace ON public.marketplace_listings;
CREATE TRIGGER trg_audit_marketplace
  AFTER UPDATE OR DELETE ON public.marketplace_listings
  FOR EACH ROW EXECUTE FUNCTION public.log_admin_action_trigger();
