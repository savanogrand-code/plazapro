-- ==============================================================================
-- FIX F10 — Fix Storage Path Policy for verification-docs bucket
-- Migration: 20260005_fix_storage_policy.sql
--
-- Changes:
--   1. Drops the old overly-permissive "Authenticated users upload KYC" policy
--      and any existing "Users upload own KYC" variant
--   2. Creates path-scoped INSERT policy: users can only upload into their own
--      subfolder (storage.foldername(name))[1] must equal auth.uid()::text
--   3. Creates path-scoped SELECT policy for users to view only their own files
--   4. Creates admin SELECT policy to view all KYC files
-- ==============================================================================

DROP POLICY IF EXISTS "Users upload own KYC"            ON storage.objects;
DROP POLICY IF EXISTS "Authenticated users upload KYC"  ON storage.objects;
DROP POLICY IF EXISTS "Users upload own KYC folder"     ON storage.objects;
DROP POLICY IF EXISTS "Users view own KYC files"        ON storage.objects;
DROP POLICY IF EXISTS "Admins view all KYC files"       ON storage.objects;

CREATE POLICY "Users upload own KYC folder"
  ON storage.objects FOR INSERT
  WITH CHECK (
    bucket_id = 'verification-docs'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );

CREATE POLICY "Users view own KYC files"
  ON storage.objects FOR SELECT
  USING (
    bucket_id = 'verification-docs'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );

CREATE POLICY "Admins view all KYC files"
  ON storage.objects FOR SELECT
  USING (
    bucket_id = 'verification-docs'
    AND public.is_admin()
  );
