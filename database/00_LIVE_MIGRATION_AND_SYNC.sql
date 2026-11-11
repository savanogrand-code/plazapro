-- ==============================================================================
-- PLAZA SUPER-APP — 00: LIVE DATABASE MIGRATION & RECONCILIATION SCRIPT
-- Target: Existing Live Supabase Database (Idempotent, Safe Rerun)
-- Description: Reconciles live table differences, creates missing security tables,
--              aligns column names, resolves enum/role constraints, sets up search_path,
--              enforces Zero-Trust RLS, and fixes indexes without breaking existing data.
-- ==============================================================================

BEGIN;

-- ==============================================================================
-- 1. EXTENSIONS & SCHEMAS
-- ==============================================================================
CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS "pgcrypto" WITH SCHEMA extensions;

-- ==============================================================================
-- 2. SEED CAMPUSES BASELINE FIRST (PREVENTS FOREIGN KEY VIOLATIONS)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.campuses (
  id          TEXT PRIMARY KEY,
  name        TEXT NOT NULL,
  code        TEXT,
  short_name  TEXT,
  state       TEXT DEFAULT 'Nasarawa',
  city        TEXT DEFAULT 'Lafia',
  is_active   BOOLEAN DEFAULT true,
  created_at  TIMESTAMPTZ DEFAULT NOW() NOT NULL
);

ALTER TABLE public.campuses
  ADD COLUMN IF NOT EXISTS code TEXT,
  ADD COLUMN IF NOT EXISTS short_name TEXT;

UPDATE public.campuses SET code = short_name WHERE code IS NULL AND short_name IS NOT NULL;
UPDATE public.campuses SET short_name = code WHERE short_name IS NULL AND code IS NOT NULL;

CREATE OR REPLACE FUNCTION public.sync_campus_code_columns()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.short_name IS NOT NULL AND NEW.code IS NULL THEN
    NEW.code := NEW.short_name;
  ELSIF NEW.code IS NOT NULL AND NEW.short_name IS NULL THEN
    NEW.short_name := NEW.code;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_campus_code ON public.campuses;
CREATE TRIGGER trg_sync_campus_code
  BEFORE INSERT OR UPDATE ON public.campuses
  FOR EACH ROW EXECUTE FUNCTION public.sync_campus_code_columns();

ALTER TABLE public.campuses ENABLE ROW LEVEL SECURITY;

INSERT INTO public.campuses (id, name, code, short_name, state, city, is_active)
VALUES
  ('fulafia', 'Federal University of Lafia', 'FULAFIA', 'FULAFIA', 'Nasarawa', 'Lafia', true),
  ('unilag', 'University of Lagos', 'UNILAG', 'UNILAG', 'Lagos', 'Akoka', false),
  ('futo', 'Federal University of Technology Owerri', 'FUTO', 'FUTO', 'Imo', 'Owerri', false)
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name,
  code = EXCLUDED.code,
  short_name = EXCLUDED.short_name,
  is_active = EXCLUDED.is_active;

-- ==============================================================================
-- 3. PROFILES: HARMONIZE ROLE & VERIFICATION STATUS CONSTRAINTS
-- ==============================================================================
-- 3.1 Safely expand verification_status enum if it exists as an enum in PostgreSQL
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_type WHERE typname = 'verification_status') THEN
    BEGIN
      ALTER TYPE public.verification_status ADD VALUE IF NOT EXISTS 'approved';
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
    BEGIN
      ALTER TYPE public.verification_status ADD VALUE IF NOT EXISTS 'verified';
    EXCEPTION WHEN duplicate_object THEN NULL;
    END;
  END IF;
END $$;

-- 3.2 Ensure all required columns exist on profiles
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS phone TEXT,
  ADD COLUMN IF NOT EXISTS phone_number TEXT,
  ADD COLUMN IF NOT EXISTS user_type TEXT DEFAULT 'user',
  ADD COLUMN IF NOT EXISTS is_verified BOOLEAN DEFAULT false,
  ADD COLUMN IF NOT EXISTS verification_status TEXT DEFAULT 'unverified',
  ADD COLUMN IF NOT EXISTS campus_id TEXT REFERENCES public.campuses(id) ON DELETE SET DEFAULT DEFAULT 'fulafia',
  ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ DEFAULT NOW();

-- 3.3 Reconcile profiles_role_check constraint to permit both legacy and current roles
ALTER TABLE public.profiles
  DROP CONSTRAINT IF EXISTS profiles_role_check,
  DROP CONSTRAINT IF EXISTS profiles_role_check1,
  DROP CONSTRAINT IF EXISTS check_valid_role;

ALTER TABLE public.profiles
  ADD CONSTRAINT profiles_role_check
  CHECK (role IN ('student', 'landlord', 'both', 'guest', 'user', 'vendor', 'moderator', 'admin', 'super_admin'));

-- ==============================================================================
-- 4. PRIVATE KYC VERIFICATION VAULT (F9 FIX)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.user_kyc (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id             UUID UNIQUE NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  nin_url             TEXT,
  student_id_url      TEXT,
  selfie_with_id_url  TEXT,
  property_doc_url    TEXT,
  matric_number       TEXT,
  status              TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'verified', 'rejected', 'unverified')),
  rejection_reason    TEXT,
  created_at          TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  updated_at          TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.user_kyc ENABLE ROW LEVEL SECURITY;

-- Backfill from profiles if profiles still contains KYC columns from legacy schema
DO $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public' AND table_name = 'profiles' AND column_name = 'nin_url'
  ) THEN
    INSERT INTO public.user_kyc (user_id, nin_url, student_id_url, selfie_with_id_url, matric_number)
    SELECT id, nin_url, student_id_url, selfie_with_id_url, matric_number
    FROM public.profiles
    WHERE nin_url IS NOT NULL OR student_id_url IS NOT NULL
    ON CONFLICT (user_id) DO NOTHING;
  END IF;
END $$;

-- ==============================================================================
-- 5. REVIEWS: RESOLVE COLUMN MISMATCH (reviewee_id vs target_user_id)
-- ==============================================================================
-- Ensure reviews table has both columns for backwards and forwards compatibility
ALTER TABLE public.reviews
  ADD COLUMN IF NOT EXISTS reviewee_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  ADD COLUMN IF NOT EXISTS target_user_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  ADD COLUMN IF NOT EXISTS deal_id UUID,
  ADD COLUMN IF NOT EXISTS listing_type TEXT DEFAULT 'marketplace';

-- Synchronize existing data between the two columns
UPDATE public.reviews
SET reviewee_id = target_user_id
WHERE reviewee_id IS NULL AND target_user_id IS NOT NULL;

UPDATE public.reviews
SET target_user_id = reviewee_id
WHERE target_user_id IS NULL AND reviewee_id IS NOT NULL;

-- Trigger to keep target_user_id and reviewee_id in sync automatically
CREATE OR REPLACE FUNCTION public.sync_review_user_columns()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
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

-- Index the canonical reviewee_id column
CREATE INDEX IF NOT EXISTS idx_reviews_reviewee ON public.reviews (reviewee_id);

-- ==============================================================================
-- 6. TRANSACTIONS: RESOLVE USER_ID VS BUYER_ID / SELLER_ID (IMMUTABLE AUDIT)
-- ==============================================================================
-- Add buyer_id, seller_id, and user_id so both schemas function seamlessly
ALTER TABLE public.transactions
  ADD COLUMN IF NOT EXISTS buyer_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS seller_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS campus_id TEXT REFERENCES public.campuses(id) ON DELETE SET DEFAULT DEFAULT 'fulafia',
  ADD COLUMN IF NOT EXISTS metadata JSONB DEFAULT '{}'::jsonb;

-- Backfill user_id from buyer_id and vice-versa
UPDATE public.transactions
SET user_id = buyer_id
WHERE user_id IS NULL AND buyer_id IS NOT NULL;

UPDATE public.transactions
SET buyer_id = user_id
WHERE buyer_id IS NULL AND user_id IS NOT NULL;

-- Trigger to sync user_id and buyer_id
CREATE OR REPLACE FUNCTION public.sync_transaction_user_columns()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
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

CREATE INDEX IF NOT EXISTS idx_transactions_buyer ON public.transactions (buyer_id);
CREATE INDEX IF NOT EXISTS idx_transactions_user ON public.transactions (user_id);
CREATE INDEX IF NOT EXISTS idx_transactions_created_at ON public.transactions (created_at DESC);

-- ==============================================================================
-- 7. OFFERS: RESOLVE AMOUNT VS OFFER_AMOUNT
-- ==============================================================================
ALTER TABLE public.offers
  ADD COLUMN IF NOT EXISTS amount NUMERIC,
  ADD COLUMN IF NOT EXISTS offer_amount NUMERIC,
  ADD COLUMN IF NOT EXISTS counter_amount NUMERIC,
  ADD COLUMN IF NOT EXISTS handover_code TEXT,
  ADD COLUMN IF NOT EXISTS seller_confirmed_at TIMESTAMPTZ,
  ADD COLUMN IF NOT EXISTS buyer_confirmed_at TIMESTAMPTZ;

-- Backfill
UPDATE public.offers SET amount = offer_amount WHERE amount IS NULL AND offer_amount IS NOT NULL;
UPDATE public.offers SET offer_amount = amount WHERE offer_amount IS NULL AND amount IS NOT NULL;

-- Trigger to sync amount and offer_amount
CREATE OR REPLACE FUNCTION public.sync_offer_amount_columns()
RETURNS TRIGGER LANGUAGE plpgsql AS $$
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

-- ==============================================================================
-- 8. CONVERSATIONS & MESSAGES
-- ==============================================================================
-- Safely ensure listing_id is TEXT so both UUIDs and strings can be stored
DO $$
BEGIN
  ALTER TABLE public.conversations ALTER COLUMN listing_id TYPE TEXT USING listing_id::TEXT;
EXCEPTION WHEN OTHERS THEN NULL;
END $$;

ALTER TABLE public.messages
  ADD COLUMN IF NOT EXISTS media_url TEXT,
  ADD COLUMN IF NOT EXISTS media_type TEXT,
  ADD COLUMN IF NOT EXISTS is_read BOOLEAN DEFAULT false;

-- ==============================================================================
-- 9. CAMPUS EVENTS, TICKET TIERS & EVENT TICKETS (F6 & F15 FIXES)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.campus_event_ticket_tiers (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id    UUID REFERENCES public.campus_events(id) ON DELETE CASCADE NOT NULL,
  name        TEXT NOT NULL,
  price       INTEGER NOT NULL DEFAULT 0,
  capacity    INTEGER NOT NULL DEFAULT 100,
  sold_count  INTEGER NOT NULL DEFAULT 0,
  perks       TEXT[] DEFAULT '{}',
  created_at  TIMESTAMPTZ DEFAULT NOW()
);
ALTER TABLE public.campus_event_ticket_tiers ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.event_tickets
  ADD COLUMN IF NOT EXISTS ticket_tier_id UUID REFERENCES public.campus_event_ticket_tiers(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS payment_reference TEXT,
  ADD COLUMN IF NOT EXISTS payment_method TEXT DEFAULT 'paystack',
  ADD COLUMN IF NOT EXISTS is_paid BOOLEAN DEFAULT false;

-- F15: Add UNIQUE constraint on payment_reference to prevent double-minting
DO $$
BEGIN
  ALTER TABLE public.event_tickets
    ADD CONSTRAINT event_tickets_payment_reference_key UNIQUE (payment_reference);
EXCEPTION WHEN OTHERS THEN NULL;
END $$;

-- ==============================================================================
-- 10. CAMPUS ANNOUNCEMENTS (F27 FIX)
-- ==============================================================================
ALTER TABLE public.campus_announcements
  ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS target_audience TEXT DEFAULT 'all';

CREATE INDEX IF NOT EXISTS idx_announcements_active ON public.campus_announcements (is_active, created_at DESC);

-- ==============================================================================
-- 11. RATE LIMITS FOR SMS OTP (F17 FIX)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.rate_limits (
  key           TEXT PRIMARY KEY,
  count         INTEGER NOT NULL DEFAULT 1,
  window_start  BIGINT NOT NULL,
  created_at    TIMESTAMPTZ DEFAULT NOW(),
  updated_at    TIMESTAMPTZ DEFAULT NOW()
);
ALTER TABLE public.rate_limits ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 12. ADMIN INVITATIONS (EXPLICIT EXTENSIONS SCHEMA QUALIFIER)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.admin_invitations (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email       TEXT UNIQUE NOT NULL,
  role        TEXT NOT NULL DEFAULT 'moderator' CHECK (role IN ('moderator', 'admin', 'super_admin')),
  invited_by  UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  token       TEXT UNIQUE NOT NULL DEFAULT encode(extensions.gen_random_bytes(24), 'hex'),
  is_used     BOOLEAN DEFAULT false,
  expires_at  TIMESTAMPTZ DEFAULT NOW() + INTERVAL '7 days',
  created_at  TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.admin_invitations ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 13. AUTOMATED UPDATED_AT TRIGGER HELPER
-- ==============================================================================
CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER
LANGUAGE plpgsql AS $$
BEGIN
  NEW.updated_at = NOW();
  RETURN NEW;
END;
$$;

DO $$
DECLARE
  t TEXT;
BEGIN
  FOR t IN SELECT table_name FROM information_schema.columns
           WHERE table_schema = 'public' AND column_name = 'updated_at'
  LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS trg_set_updated_at ON public.%I', t);
    EXECUTE format('CREATE TRIGGER trg_set_updated_at BEFORE UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.set_updated_at()', t);
  END LOOP;
END $$;

-- ==============================================================================
-- 14. SECURITY DEFINER GUARDS (F5, F14, F33 FIXES WITH search_path = public)
-- ==============================================================================
CREATE OR REPLACE FUNCTION public.is_super_admin()
RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND role = 'super_admin'
  );
$$;

CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND role IN ('admin', 'super_admin')
  );
$$;

CREATE OR REPLACE FUNCTION public.is_moderator()
RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid() AND role IN ('moderator', 'admin', 'super_admin')
  );
$$;

-- Protect Profile Roles & Verification Status (F2 & F5)
CREATE OR REPLACE FUNCTION public.protect_profile_roles()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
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

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_protect_profile_roles ON public.profiles;
CREATE TRIGGER trg_protect_profile_roles
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.protect_profile_roles();

-- Admin Audit Logs Column Harmonization
ALTER TABLE public.admin_audit_logs
  ADD COLUMN IF NOT EXISTS target_user_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS target_id UUID;

-- Two-Way KYC Transition Function (F34 Fix)
CREATE OR REPLACE FUNCTION public.admin_set_kyc_status(
  target_user_id UUID,
  new_status     TEXT,
  reason         TEXT DEFAULT NULL
)
RETURNS VOID LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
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

  UPDATE public.profiles
  SET
    verification_status = new_status,
    is_verified = v_is_verified,
    verified_at = CASE WHEN v_is_verified THEN NOW() ELSE verified_at END,
    rejection_reason = CASE WHEN new_status = 'rejected' THEN reason ELSE NULL END,
    updated_at = NOW()
  WHERE id = target_user_id;

  UPDATE public.user_kyc
  SET
    status = new_status,
    rejection_reason = CASE WHEN new_status = 'rejected' THEN reason ELSE NULL END,
    reviewed_at = NOW(),
    reviewed_by = auth.uid(),
    updated_at = NOW()
  WHERE user_id = target_user_id;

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

-- Platform Analytics RPC (F47 Fix)
CREATE OR REPLACE FUNCTION public.get_platform_analytics()
RETURNS JSONB LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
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

  SELECT
    COUNT(*),
    COUNT(*) FILTER (WHERE is_verified = true OR verification_status IN ('verified', 'approved')),
    COUNT(*) FILTER (WHERE role IN ('vendor', 'landlord', 'both', 'moderator', 'admin', 'super_admin'))
  INTO
    v_total_users,
    v_verified_students,
    v_total_landlords
  FROM public.profiles;

  SELECT
    COUNT(*) FILTER (WHERE status = 'active'),
    COALESCE(SUM(price) FILTER (WHERE status = 'active'), 0)
  INTO
    v_active_market_listings,
    v_total_traded_volume
  FROM public.marketplace_listings;

  SELECT
    COUNT(*) FILTER (WHERE status = 'active'),
    v_total_traded_volume + COALESCE(SUM(rent_amount) FILTER (WHERE status = 'active'), 0)
  INTO
    v_active_housing_listings,
    v_total_traded_volume
  FROM public.listings;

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

-- ==============================================================================
-- 15. ZERO-TRUST ROW LEVEL SECURITY POLICIES
-- ==============================================================================
-- 15.1 user_kyc
DROP POLICY IF EXISTS "Users view own KYC" ON public.user_kyc;
CREATE POLICY "Users view own KYC" ON public.user_kyc FOR SELECT USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users submit own KYC" ON public.user_kyc;
CREATE POLICY "Users submit own KYC" ON public.user_kyc FOR INSERT WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users update own KYC" ON public.user_kyc;
CREATE POLICY "Users update own KYC" ON public.user_kyc FOR UPDATE USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Admins view all KYC" ON public.user_kyc;
CREATE POLICY "Admins view all KYC" ON public.user_kyc FOR SELECT USING (public.is_admin());

DROP POLICY IF EXISTS "Admins update KYC status" ON public.user_kyc;
CREATE POLICY "Admins update KYC status" ON public.user_kyc FOR UPDATE USING (public.is_admin());

-- 15.2 event_tickets (F6 Fix: Prevent Client Minting)
DROP POLICY IF EXISTS "Users view own tickets" ON public.event_tickets;
CREATE POLICY "Users view own tickets" ON public.event_tickets FOR SELECT
  USING (
    auth.uid() = user_id
    OR public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.campus_events e
      WHERE e.id = event_tickets.event_id AND e.organizer_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "Users can insert their own tickets." ON public.event_tickets;
DROP POLICY IF EXISTS "Users can insert event tickets." ON public.event_tickets;
DROP POLICY IF EXISTS "Users insert own tickets" ON public.event_tickets;
DROP POLICY IF EXISTS "Service role inserts tickets" ON public.event_tickets;
CREATE POLICY "Service role inserts tickets" ON public.event_tickets FOR INSERT
  TO service_role WITH CHECK (true);

DROP POLICY IF EXISTS "Admins manage tickets" ON public.event_tickets;
CREATE POLICY "Admins manage tickets" ON public.event_tickets FOR ALL USING (public.is_admin());

-- 15.3 transactions (F18 Fix: Immutable Ledger)
DROP POLICY IF EXISTS "Users view own transactions" ON public.transactions;
CREATE POLICY "Users view own transactions" ON public.transactions FOR SELECT
  USING (auth.uid() = user_id OR auth.uid() = buyer_id);

DROP POLICY IF EXISTS "Admins read transactions" ON public.transactions;
CREATE POLICY "Admins read transactions" ON public.transactions FOR SELECT
  USING (public.is_admin());

DROP POLICY IF EXISTS "Service role inserts transactions" ON public.transactions;
CREATE POLICY "Service role inserts transactions" ON public.transactions FOR INSERT
  TO service_role WITH CHECK (true);

-- 15.4 notifications (F19 Fix: Scoped Inserts)
DROP POLICY IF EXISTS "Users read own notifications" ON public.notifications;
CREATE POLICY "Users read own notifications" ON public.notifications FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users update own notification read state" ON public.notifications;
CREATE POLICY "Users update own notification read state" ON public.notifications FOR UPDATE
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Service role inserts notifications" ON public.notifications;
CREATE POLICY "Service role inserts notifications" ON public.notifications FOR INSERT
  TO service_role WITH CHECK (true);

-- 15.5 rate_limits (F17 Fix: Service Role Only)
DROP POLICY IF EXISTS "Service role manages rate limits" ON public.rate_limits;
CREATE POLICY "Service role manages rate limits" ON public.rate_limits FOR ALL
  TO service_role USING (true) WITH CHECK (true);

-- 15.6 campus_event_ticket_tiers
DROP POLICY IF EXISTS "Ticket tiers viewable by everyone" ON public.campus_event_ticket_tiers;
CREATE POLICY "Ticket tiers viewable by everyone" ON public.campus_event_ticket_tiers FOR SELECT USING (true);

DROP POLICY IF EXISTS "Organizers manage ticket tiers" ON public.campus_event_ticket_tiers;
CREATE POLICY "Organizers manage ticket tiers" ON public.campus_event_ticket_tiers FOR ALL
  USING (
    public.is_admin() OR EXISTS (
      SELECT 1 FROM public.campus_events e
      WHERE e.id = campus_event_ticket_tiers.event_id AND e.organizer_id = auth.uid()
    )
  );

-- ==============================================================================
-- 16. STORAGE BUCKET POLICIES (F10 & F16 FIXES)
-- ==============================================================================
INSERT INTO storage.buckets (id, name, public)
VALUES
  ('verification-docs', 'verification-docs', false),
  ('chat-media', 'chat-media', false),
  ('listing-photos', 'listing-photos', true),
  ('academic-vault', 'academic-vault', true),
  ('avatars', 'avatars', true)
ON CONFLICT (id) DO UPDATE SET public = EXCLUDED.public;

DROP POLICY IF EXISTS "Users upload own KYC documents" ON storage.objects;
CREATE POLICY "Users upload own KYC documents" ON storage.objects FOR INSERT
  WITH CHECK (
    bucket_id = 'verification-docs'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );

DROP POLICY IF EXISTS "Users view own KYC documents" ON storage.objects;
CREATE POLICY "Users view own KYC documents" ON storage.objects FOR SELECT
  USING (
    bucket_id = 'verification-docs'
    AND (
      auth.uid()::text = (storage.foldername(name))[1]
      OR public.is_admin()
    )
  );

DROP POLICY IF EXISTS "Authenticated users upload chat media" ON storage.objects;
CREATE POLICY "Authenticated users upload chat media" ON storage.objects FOR INSERT
  WITH CHECK (
    bucket_id = 'chat-media'
    AND auth.role() = 'authenticated'
  );

DROP POLICY IF EXISTS "Authenticated users read chat media" ON storage.objects;
CREATE POLICY "Authenticated users read chat media" ON storage.objects FOR SELECT
  USING (
    bucket_id = 'chat-media'
    AND auth.role() = 'authenticated'
  );

-- ==============================================================================
-- 17. CLEAN UP REDUNDANT INDEXES
-- ==============================================================================
-- UNIQUE constraints already create B-tree indexes; drop duplicate explicit indexes
DROP INDEX IF EXISTS public.idx_user_kyc_user;
DROP INDEX IF EXISTS public.idx_event_tickets_payment_ref;
DROP INDEX IF EXISTS public.idx_ambassadors_code;

COMMIT;

-- Verify Migration Success:
SELECT 'Plaza Live Migration Completed Successfully!' AS status;
