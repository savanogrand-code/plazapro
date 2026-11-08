-- ==============================================================================
-- FIX F33 — Granular Role Guard Functions (is_admin vs is_moderator)
-- Migration: 20260013_fix_is_admin.sql
--
-- Restricts public.is_admin() to 'admin' and 'super_admin' roles only.
-- Introduces public.is_moderator() for content moderation permissions.
-- Prevents moderators from accessing full financial and administrative functions.
-- ==============================================================================

-- 1. Full Admin Guard (Admin & Super Admin only)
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

-- 2. Staff / Moderator Guard (Moderator, Admin, Super Admin)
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

-- 3. Update reports table policy to allow moderators to review reported content
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.tables WHERE table_schema = 'public' AND table_name = 'reports') THEN
    DROP POLICY IF EXISTS "Moderators manage reports" ON public.reports;
    CREATE POLICY "Moderators manage reports"
      ON public.reports
      FOR ALL
      USING (public.is_moderator());
  END IF;
END $$;
