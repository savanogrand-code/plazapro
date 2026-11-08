-- ==============================================================================
-- FIX F9 — Move KYC PII out of public.profiles
-- Migration: 20260004_move_kyc_pii.sql
--
-- Changes:
--   1. Creates public.user_kyc table if it does not already exist
--      (note: a version exists in plaza_kyc_and_security_hardening.sql using
--       user_id as PK; this version adds a surrogate UUID 'id' column per spec
--       and uses UNIQUE on user_id for the ON CONFLICT target)
--   2. Enables RLS on user_kyc
--   3. Migrates existing KYC columns from profiles → user_kyc
--   4. Drops PII columns from profiles
--   5. Applies granular RLS policies on user_kyc
-- ==============================================================================

-- Step 1: Ensure user_kyc table exists with the required schema
CREATE TABLE IF NOT EXISTS public.user_kyc (
  id                  UUID        PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id             UUID        UNIQUE NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  nin_url             TEXT,
  student_id_url      TEXT,
  selfie_with_id_url  TEXT,
  property_doc_url    TEXT,
  matric_number       TEXT,
  created_at          TIMESTAMPTZ DEFAULT NOW(),
  updated_at          TIMESTAMPTZ DEFAULT NOW()
);

ALTER TABLE public.user_kyc ENABLE ROW LEVEL SECURITY;

-- Step 2: Migrate existing PII data from profiles → user_kyc
-- (safe to run even if columns have already been dropped — the INSERT will simply
--  find no rows if profiles no longer has these columns; we wrap in a DO block)
DO $$
BEGIN
  -- Only attempt migration if the source columns still exist in profiles
  IF EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name   = 'profiles'
      AND column_name  = 'nin_url'
  ) THEN
    INSERT INTO public.user_kyc (user_id, nin_url, student_id_url, selfie_with_id_url, property_doc_url, matric_number)
    SELECT id, nin_url, student_id_url, selfie_with_id_url, property_doc_url, matric_number
    FROM public.profiles
    WHERE nin_url             IS NOT NULL
       OR student_id_url      IS NOT NULL
       OR selfie_with_id_url  IS NOT NULL
    ON CONFLICT (user_id) DO NOTHING;
  END IF;
END;
$$;

-- Step 3: Drop PII columns from profiles (idempotent)
ALTER TABLE public.profiles
  DROP COLUMN IF EXISTS nin_url,
  DROP COLUMN IF EXISTS student_id_url,
  DROP COLUMN IF EXISTS selfie_with_id_url,
  DROP COLUMN IF EXISTS property_doc_url,
  DROP COLUMN IF EXISTS matric_number;

-- Step 4: Granular RLS policies on user_kyc
-- Drop old combined policies that may exist from earlier schema files
DROP POLICY IF EXISTS "Users and admins can view own kyc"       ON public.user_kyc;
DROP POLICY IF EXISTS "Users can insert own kyc"                ON public.user_kyc;
DROP POLICY IF EXISTS "Users and admins can update kyc"         ON public.user_kyc;

-- Drop any policies with names from spec (idempotent re-create below)
DROP POLICY IF EXISTS "Users view own KYC"    ON public.user_kyc;
DROP POLICY IF EXISTS "Admins view all KYC"   ON public.user_kyc;
DROP POLICY IF EXISTS "Users insert own KYC"  ON public.user_kyc;
DROP POLICY IF EXISTS "Users update own KYC"  ON public.user_kyc;
DROP POLICY IF EXISTS "Admins update KYC"     ON public.user_kyc;

CREATE POLICY "Users view own KYC"
  ON public.user_kyc FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Users insert own KYC"
  ON public.user_kyc FOR INSERT
  WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users update own KYC"
  ON public.user_kyc FOR UPDATE
  USING (auth.uid() = user_id);

CREATE POLICY "Admins view all KYC"
  ON public.user_kyc FOR SELECT
  USING (public.is_admin());

CREATE POLICY "Admins update KYC"
  ON public.user_kyc FOR UPDATE
  USING (public.is_admin());
