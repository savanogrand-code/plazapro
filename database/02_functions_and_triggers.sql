-- ==============================================================================
-- PLAZA SUPER-APP — 02: FUNCTIONS, TRIGGERS & BUSINESS LOGIC
-- Description: Security Definer Guards, Automatic Profile Provisioning,
--              Role Protection Triggers, KYC Transitions, and Analytics RPC.
-- Run Order: 2 of 4 (or run 00_LIVE_MIGRATION_AND_SYNC.sql for existing databases)
-- Target: Supabase / PostgreSQL 15+
-- ==============================================================================

-- ==============================================================================
-- 1. SECURITY DEFINER ROLE GUARDS (F5 & F33 FIXES WITH search_path = public)
-- ==============================================================================

-- Super Admin: Full root privileges (role assignment, financial overrides)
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
  );
$$;

-- Admin: Super Admin + General Staff Admins
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid()
      AND role IN ('admin', 'super_admin')
  );
$$;

-- Moderator: Content moderation & reports management
CREATE OR REPLACE FUNCTION public.is_moderator()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid()
      AND role IN ('moderator', 'admin', 'super_admin')
  );
$$;

-- ==============================================================================
-- 2. AUTOMATIC PROFILE PROVISIONING ON AUTH.USERS INSERT
-- ==============================================================================
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_full_name TEXT;
  v_phone     TEXT;
BEGIN
  v_full_name := COALESCE(
    NEW.raw_user_meta_data->>'full_name',
    NEW.raw_user_meta_data->>'name',
    SPLIT_PART(NEW.email, '@', 1),
    'Campus Student'
  );

  v_phone := COALESCE(
    NEW.raw_user_meta_data->>'phone',
    NEW.phone,
    ''
  );

  INSERT INTO public.profiles (
    id,
    full_name,
    email,
    phone,
    phone_number,
    role,
    user_type,
    is_verified,
    verification_status,
    campus_id,
    created_at,
    updated_at
  ) VALUES (
    NEW.id,
    v_full_name,
    NEW.email,
    v_phone,
    v_phone,
    'user',
    'user',
    false,
    'unverified',
    'fulafia',
    NOW(),
    NOW()
  )
  ON CONFLICT (id) DO UPDATE SET
    email = EXCLUDED.email,
    updated_at = NOW();

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- ==============================================================================
-- 3. ROLE & KYC IMMUTABILITY TRIGGER (F2 & F5 FIXES)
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

  -- 1. On INSERT: standard users can never self-assign administrative roles, is_admin flag, or verified status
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

  -- 2. On UPDATE: Guard is_admin flag
  IF (NEW.is_admin IS DISTINCT FROM OLD.is_admin)
     AND NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Access denied: Only a Super Admin can modify the is_admin flag.';
  END IF;

  -- 3. On UPDATE: Guard verification_status and is_verified (F2 Fix)
  IF (NEW.verification_status IS DISTINCT FROM OLD.verification_status)
     AND NOT public.is_admin() THEN
    RAISE EXCEPTION 'Access denied: Only administrators can modify verification_status.';
  END IF;

  IF (NEW.is_verified IS DISTINCT FROM OLD.is_verified)
     AND NOT public.is_admin() THEN
    RAISE EXCEPTION 'Access denied: Only administrators can modify is_verified flag.';
  END IF;

  -- 4. On UPDATE: Guard role and user_type elevation (F5 Fix)
  IF (NEW.role IN ('admin', 'super_admin', 'moderator') OR NEW.user_type IN ('admin', 'super_admin', 'moderator'))
     AND ((NEW.role IS DISTINCT FROM OLD.role) OR (NEW.user_type IS DISTINCT FROM OLD.user_type))
     AND NOT public.is_super_admin() THEN
    RAISE EXCEPTION 'Access denied: Only a Super Admin can promote users to staff or administrative roles.';
  END IF;

  -- Standard role changes (user <-> vendor, student <-> landlord) allowed for owner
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

-- ==============================================================================
-- 4. ALIAS SYNCHRONIZATION TRIGGERS (BACKWARDS COMPATIBILITY)
-- ==============================================================================

-- Profiles: phone <-> phone_number, role <-> user_type
CREATE OR REPLACE FUNCTION public.sync_profile_aliases()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.phone IS NOT NULL AND NEW.phone_number IS NULL THEN
    NEW.phone_number := NEW.phone;
  ELSIF NEW.phone_number IS NOT NULL AND NEW.phone IS NULL THEN
    NEW.phone := NEW.phone_number;
  END IF;

  IF NEW.role IS NOT NULL AND NEW.user_type IS NULL THEN
    NEW.user_type := NEW.role;
  ELSIF NEW.user_type IS NOT NULL AND NEW.role IS NULL THEN
    NEW.role := NEW.user_type;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_profile_aliases ON public.profiles;
CREATE TRIGGER trg_sync_profile_aliases
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.sync_profile_aliases();

-- Reviews: reviewee_id <-> target_user_id
CREATE OR REPLACE FUNCTION public.sync_review_user_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.reviewee_id IS NOT NULL AND NEW.target_user_id IS NULL THEN
    NEW.target_user_id := NEW.reviewee_id;
  ELSIF NEW.target_user_id IS NOT NULL AND NEW.reviewee_id IS NULL THEN
    NEW.reviewee_id := NEW.target_user_id;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_review_columns ON public.reviews;
CREATE TRIGGER trg_sync_review_columns
  BEFORE INSERT OR UPDATE ON public.reviews
  FOR EACH ROW EXECUTE FUNCTION public.sync_review_user_columns();

-- Transactions: buyer_id <-> user_id
CREATE OR REPLACE FUNCTION public.sync_transaction_user_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.user_id IS NOT NULL AND NEW.buyer_id IS NULL THEN
    NEW.buyer_id := NEW.user_id;
  ELSIF NEW.buyer_id IS NOT NULL AND NEW.user_id IS NULL THEN
    NEW.user_id := NEW.buyer_id;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_transaction_columns ON public.transactions;
CREATE TRIGGER trg_sync_transaction_columns
  BEFORE INSERT OR UPDATE ON public.transactions
  FOR EACH ROW EXECUTE FUNCTION public.sync_transaction_user_columns();

-- Offers: amount <-> offer_amount
CREATE OR REPLACE FUNCTION public.sync_offer_amount_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.amount IS NOT NULL AND NEW.offer_amount IS NULL THEN
    NEW.offer_amount := NEW.amount;
  ELSIF NEW.offer_amount IS NOT NULL AND NEW.amount IS NULL THEN
    NEW.amount := NEW.offer_amount;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_offer_columns ON public.offers;
CREATE TRIGGER trg_sync_offer_columns
  BEFORE INSERT OR UPDATE ON public.offers
  FOR EACH ROW EXECUTE FUNCTION public.sync_offer_amount_columns();

-- Listings: owner_id <-> user_id
CREATE OR REPLACE FUNCTION public.sync_listing_aliases()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.owner_id IS NOT NULL AND NEW.user_id IS NULL THEN
    NEW.user_id := NEW.owner_id;
  ELSIF NEW.user_id IS NOT NULL AND NEW.owner_id IS NULL THEN
    NEW.owner_id := NEW.user_id;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_listing_aliases ON public.listings;
CREATE TRIGGER trg_sync_listing_aliases
  BEFORE INSERT OR UPDATE ON public.listings
  FOR EACH ROW EXECUTE FUNCTION public.sync_listing_aliases();

-- Food Items: kitchen_id <-> vendor_id, name <-> title
CREATE OR REPLACE FUNCTION public.sync_food_item_aliases()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF NEW.kitchen_id IS NOT NULL AND NEW.vendor_id IS NULL THEN
    NEW.vendor_id := NEW.kitchen_id;
  ELSIF NEW.vendor_id IS NOT NULL AND NEW.kitchen_id IS NULL THEN
    NEW.kitchen_id := NEW.vendor_id;
  END IF;

  IF NEW.name IS NOT NULL AND NEW.title IS NULL THEN
    NEW.title := NEW.name;
  ELSIF NEW.title IS NOT NULL AND NEW.name IS NULL THEN
    NEW.name := NEW.title;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_food_item_aliases ON public.food_items;
CREATE TRIGGER trg_sync_food_item_aliases
  BEFORE INSERT OR UPDATE ON public.food_items
  FOR EACH ROW EXECUTE FUNCTION public.sync_food_item_aliases();

-- ==============================================================================
-- 5. TWO-WAY KYC STATUS MANAGEMENT (F34 FIX)
-- ==============================================================================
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

  -- Update profiles
  UPDATE public.profiles
  SET
    verification_status = new_status,
    is_verified = v_is_verified,
    verified_at = CASE WHEN v_is_verified THEN NOW() ELSE verified_at END,
    rejection_reason = CASE WHEN new_status = 'rejected' THEN reason ELSE NULL END,
    updated_at = NOW()
  WHERE id = target_user_id;

  -- Update user_kyc
  UPDATE public.user_kyc
  SET
    status = new_status,
    rejection_reason = CASE WHEN new_status = 'rejected' THEN reason ELSE NULL END,
    reviewed_at = NOW(),
    reviewed_by = auth.uid(),
    updated_at = NOW()
  WHERE user_id = target_user_id;

  -- Record audit log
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
    'kyc',
    jsonb_build_object(
      'old_status', v_old_status,
      'new_status', new_status,
      'reason', reason
    )::text,
    NOW()
  );
END;
$$;

-- ==============================================================================
-- 6. PLATFORM ANALYTICS RPC (F47 FIX - REPLACES 1000-ROW POSTGREST FETCH)
-- ==============================================================================
CREATE OR REPLACE FUNCTION public.get_platform_analytics()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_total_users             INT;
  v_verified_students       INT;
  v_total_landlords          INT;
  v_active_market_listings  INT;
  v_active_housing_listings INT;
  v_total_services          INT;
  v_total_events            INT;
  v_total_materials         INT;
  v_total_traded_volume     NUMERIC;
BEGIN
  IF NOT public.is_moderator() THEN
    RAISE EXCEPTION 'Access denied: Staff privileges required to view platform analytics.';
  END IF;

  -- 1. Profiles metrics (Supports both student/landlord/both and user/vendor roles)
  SELECT
    COUNT(*),
    COUNT(*) FILTER (WHERE is_verified = true OR verification_status IN ('verified', 'approved')),
    COUNT(*) FILTER (WHERE role IN ('vendor', 'landlord', 'both', 'moderator', 'admin', 'super_admin'))
  INTO
    v_total_users,
    v_verified_students,
    v_total_landlords
  FROM public.profiles;

  -- 2. Marketplace listings
  SELECT
    COUNT(*) FILTER (WHERE status = 'active'),
    COALESCE(SUM(price) FILTER (WHERE status = 'active'), 0)
  INTO
    v_active_market_listings,
    v_total_traded_volume
  FROM public.marketplace_listings;

  -- 3. Housing listings
  SELECT
    COUNT(*) FILTER (WHERE status = 'active'),
    v_total_traded_volume + COALESCE(SUM(rent_amount) FILTER (WHERE status = 'active'), 0)
  INTO
    v_active_housing_listings,
    v_total_traded_volume
  FROM public.listings;

  -- 4. Counts
  SELECT COUNT(*) INTO v_total_services FROM public.campus_services;
  SELECT COUNT(*) INTO v_total_events FROM public.campus_events;
  SELECT COUNT(*) INTO v_total_materials FROM public.academic_materials;

  RETURN jsonb_build_object(
    'total_users', v_total_users,
    'verified_students', v_verified_students,
    'total_landlords', v_total_landlords,
    'active_market_listings', v_active_market_listings,
    'active_housing_listings', v_active_housing_listings,
    'total_services', v_total_services,
    'total_events', v_total_events,
    'total_materials', v_total_materials,
    'total_traded_volume', v_total_traded_volume
  );
END;
$$;
