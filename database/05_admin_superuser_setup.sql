-- ==============================================================================
-- PLAZA SUPER-APP — 05: ADMIN / SUPER-ADMIN ACCOUNT SETUP
-- Description: One-click elevation script to promote your registered account
--              to Super-Admin status in the Supabase SQL Editor.
-- Target: Supabase SQL Editor (Runs with postgres administrative privileges)
-- ==============================================================================

-- INSTRUCTIONS:
-- 1. Sign up in the Plaza App with your email address (e.g. admin@plazapro.shop)
-- 2. Replace 'YOUR_REGISTERED_EMAIL_HERE' below with your actual email
-- 3. Click "RUN" in the Supabase SQL Editor.

DO $$
DECLARE
  target_email TEXT := 'YOUR_REGISTERED_EMAIL_HERE'; -- <-- REPLACE WITH YOUR EMAIL
  target_id UUID;
BEGIN
  -- 1. Locate user in auth.users
  SELECT id INTO target_id
  FROM auth.users
  WHERE LOWER(email) = LOWER(target_email);

  IF target_id IS NULL THEN
    RAISE NOTICE 'User with email % was not found in auth.users. Please register in the app first.', target_email;
    RETURN;
  END IF;

  -- 2. Promote in public.profiles to super_admin
  UPDATE public.profiles
  SET
    role = 'super_admin',
    user_type = 'super_admin',
    is_verified = true,
    verification_status = 'approved',
    updated_at = NOW()
  WHERE id = target_id;

  -- 3. Ensure user_kyc status is approved
  INSERT INTO public.user_kyc (user_id, status, created_at, updated_at)
  VALUES (target_id, 'approved', NOW(), NOW())
  ON CONFLICT (user_id) DO UPDATE SET
    status = 'approved',
    updated_at = NOW();

  RAISE NOTICE 'SUCCESS: % (ID: %) has been promoted to SUPER_ADMIN with full privileges!', target_email, target_id;
END $$;

-- Verify the result:
-- SELECT id, full_name, email, role, is_verified, verification_status FROM public.profiles WHERE role = 'super_admin';
