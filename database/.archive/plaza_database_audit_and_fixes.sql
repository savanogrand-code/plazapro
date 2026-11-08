-- ==============================================================================
-- PLAZA COMPREHENSIVE DATABASE AUDIT & DEFECT REMEDIATION MIGRATION
-- Project: Plaza (FULAFIA Campus Super-App)
-- Operator: BT-LINKS CYBER VENTURES (BN: 8626419 | TIN: 33363106-0001)
-- ==============================================================================

-- 1. PROFILES TABLE FIXES
-- 1.1 Add missing updated_at and user_type columns
ALTER TABLE public.profiles 
  ADD COLUMN IF NOT EXISTS updated_at timestamptz DEFAULT timezone('utc'::text, now()),
  ADD COLUMN IF NOT EXISTS user_type text;

-- 1.2 Backfill updated_at from created_at
UPDATE public.profiles 
SET updated_at = coalesce(verified_at, created_at, now()) 
WHERE updated_at IS NULL;

-- 1.3 Sync role and user_type
UPDATE public.profiles 
SET user_type = role 
WHERE user_type IS NULL AND role IS NOT NULL;

-- 1.4 Upgrade sync_profile_phone trigger to also sync user_type <-> role
CREATE OR REPLACE FUNCTION public.sync_profile_phone()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  -- Phone synchronization
  IF NEW.phone_number IS NOT NULL AND NEW.phone IS NULL THEN
    NEW.phone := NEW.phone_number;
  ELSIF NEW.phone IS NOT NULL AND NEW.phone_number IS NULL THEN
    NEW.phone_number := NEW.phone;
  END IF;

  -- User type / role synchronization
  IF NEW.user_type IS NOT NULL AND NEW.role IS NULL THEN
    NEW.role := NEW.user_type;
  ELSIF NEW.role IS NOT NULL AND NEW.user_type IS NULL THEN
    NEW.user_type := NEW.role;
  END IF;

  RETURN NEW;
END;
$$;

-- 1.5 Fix enforce_profile_immutability:
-- Replaces defective trigger that locked student names and prevented admin promotions
CREATE OR REPLACE FUNCTION public.enforce_profile_immutability()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  -- Direct SQL sessions, Supabase service role, and verified platform admins can update anything
  IF session_user IN ('postgres', 'supabase_admin') 
     OR auth.role() = 'service_role' 
     OR public.is_admin() THEN
    NEW.updated_at := timezone('utc'::text, now());
    RETURN NEW;
  END IF;

  -- Regular student/user self-updates:
  -- A. Full Name: locked only IF the user has already been officially verified
  IF OLD.verification_status = 'verified' AND NEW.full_name IS DISTINCT FROM OLD.full_name THEN
    NEW.full_name := OLD.full_name;
  END IF;

  -- B. Administrative & Security Roles: Non-admins cannot elevate their role to staff
  IF NEW.role IS DISTINCT FROM OLD.role AND NEW.role IN ('admin', 'super_admin', 'moderator') THEN
    NEW.role := OLD.role;
  END IF;

  -- C. Administrative & Trust flags: Non-admins cannot self-modify
  IF NEW.is_admin IS DISTINCT FROM OLD.is_admin THEN
    NEW.is_admin := OLD.is_admin;
  END IF;

  IF NEW.is_verified IS DISTINCT FROM OLD.is_verified THEN
    NEW.is_verified := OLD.is_verified;
  END IF;

  IF NEW.is_suspended IS DISTINCT FROM OLD.is_suspended THEN
    NEW.is_suspended := OLD.is_suspended;
  END IF;

  -- D. Campus Points: Students cannot self-inflate points
  IF NEW.campus_points IS DISTINCT FROM OLD.campus_points AND NEW.campus_points > OLD.campus_points THEN
    -- Allow the verification trigger only
    IF NOT (NEW.verification_status = 'verified' AND OLD.verification_status IS DISTINCT FROM 'verified') THEN
      NEW.campus_points := OLD.campus_points;
    END IF;
  END IF;

  -- E. Username rate limiting (once per 30 days)
  IF OLD.username IS NOT NULL AND NEW.username IS DISTINCT FROM OLD.username THEN
    IF OLD.username_last_changed_at IS NOT NULL AND (now() - OLD.username_last_changed_at) < interval '30 days' THEN
      RAISE EXCEPTION 'Username can only be changed once every 30 days.';
    ELSE
      NEW.username_last_changed_at := now();
    END IF;
  ELSIF OLD.username IS NULL AND NEW.username IS NOT NULL THEN
    NEW.username_last_changed_at := now();
  END IF;

  -- Ensure updated_at is always set
  NEW.updated_at := timezone('utc'::text, now());

  RETURN NEW;
END;
$$;

-- 1.6 Drop the duplicate/conflicting protect_profile_roles trigger (now unified in enforce_profile_immutability)
DROP TRIGGER IF EXISTS trg_protect_profile_roles ON public.profiles;

-- 1.7 Add missing DELETE policy and clean up UPDATE policies on profiles
DROP POLICY IF EXISTS "Admins can update profiles." ON public.profiles;
DROP POLICY IF EXISTS "Admins can update any profile" ON public.profiles;
CREATE POLICY "Admins can update any profile" 
  ON public.profiles 
  FOR UPDATE 
  TO authenticated 
  USING ((auth.uid() = id) OR is_admin()) 
  WITH CHECK ((auth.uid() = id) OR is_admin());

DROP POLICY IF EXISTS "Users and admins can delete profiles" ON public.profiles;
CREATE POLICY "Users and admins can delete profiles" 
  ON public.profiles 
  FOR DELETE 
  TO public 
  USING ((auth.uid() = id) OR is_admin());


-- 2. MARKETPLACE_LISTINGS FIXES
-- 2.1 Add missing updated_at, is_boosted, and boost_expires_at columns
ALTER TABLE public.marketplace_listings 
  ADD COLUMN IF NOT EXISTS updated_at timestamptz DEFAULT timezone('utc'::text, now()),
  ADD COLUMN IF NOT EXISTS is_boosted boolean DEFAULT false,
  ADD COLUMN IF NOT EXISTS boost_expires_at timestamptz;

-- 2.2 Backfill boost columns from featured columns
UPDATE public.marketplace_listings 
SET is_boosted = is_featured,
    boost_expires_at = featured_until,
    updated_at = created_at
WHERE updated_at IS NULL;

-- 2.3 Update RLS on marketplace_listings so buyers can mark items sold upon deal confirmation
DROP POLICY IF EXISTS "Users can update their own marketplace listings." ON public.marketplace_listings;
DROP POLICY IF EXISTS "Admins can update any marketplace listing" ON public.marketplace_listings;
CREATE POLICY "Users can update their own marketplace listings." 
  ON public.marketplace_listings 
  FOR UPDATE 
  TO public 
  USING ((auth.uid() = seller_id) OR (auth.uid() = buyer_id) OR is_admin()) 
  WITH CHECK ((auth.uid() = seller_id) OR (auth.uid() = buyer_id) OR is_admin());


-- 3. HOUSING LISTINGS (listings) FIXES
-- 3.1 Add missing is_boosted and boost_expires_at columns
ALTER TABLE public.listings 
  ADD COLUMN IF NOT EXISTS is_boosted boolean DEFAULT false,
  ADD COLUMN IF NOT EXISTS boost_expires_at timestamptz;

-- 3.2 Backfill boost columns from featured columns
UPDATE public.listings 
SET is_boosted = is_featured,
    boost_expires_at = featured_until
WHERE is_boosted IS NULL OR (is_featured = true AND is_boosted = false);

-- 3.3 Update RLS on listings so tenant/buyer can update status when deal is agreed
DROP POLICY IF EXISTS "Users can update their own listings." ON public.listings;
DROP POLICY IF EXISTS "Admins can update any housing listing" ON public.listings;
CREATE POLICY "Users can update their own listings." 
  ON public.listings 
  FOR UPDATE 
  TO public 
  USING ((auth.uid() = owner_id) OR (auth.uid() = tenant_id) OR is_admin()) 
  WITH CHECK ((auth.uid() = owner_id) OR (auth.uid() = tenant_id) OR is_admin());


-- 4. CAMPUS_ANNOUNCEMENTS FIXES
-- 4.1 Add missing is_active column
ALTER TABLE public.campus_announcements 
  ADD COLUMN IF NOT EXISTS is_active boolean DEFAULT true;


-- 5. CAMPUS_AMBASSADORS FIXES
-- 5.1 Add columns matching Flutter Admin Console queries and form inputs
ALTER TABLE public.campus_ambassadors 
  ADD COLUMN IF NOT EXISTS student_name text,
  ADD COLUMN IF NOT EXISTS student_email text,
  ADD COLUMN IF NOT EXISTS campus text DEFAULT 'FULAFIA',
  ADD COLUMN IF NOT EXISTS is_active boolean DEFAULT true,
  ADD COLUMN IF NOT EXISTS referral_count integer DEFAULT 0,
  ADD COLUMN IF NOT EXISTS total_earned numeric DEFAULT 0;

-- 5.2 Auto-sync trigger for campus_ambassadors
CREATE OR REPLACE FUNCTION public.sync_campus_ambassador_fields()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  -- Campus name sync
  IF NEW.campus IS NOT NULL AND (NEW.campus_id IS NULL OR NEW.campus_id = '') THEN
    NEW.campus_id := lower(NEW.campus);
  ELSIF NEW.campus_id IS NOT NULL AND (NEW.campus IS NULL OR NEW.campus = '') THEN
    NEW.campus := upper(NEW.campus_id);
  END IF;

  -- Status / is_active sync
  IF NEW.is_active IS NOT NULL THEN
    NEW.status := CASE WHEN NEW.is_active THEN 'active' ELSE 'suspended' END;
  ELSIF NEW.status IS NOT NULL THEN
    NEW.is_active := (NEW.status = 'active');
  END IF;

  -- Referrals count sync
  IF NEW.referral_count IS NOT NULL AND (NEW.total_referrals IS NULL OR NEW.total_referrals = 0) THEN
    NEW.total_referrals := NEW.referral_count;
  ELSIF NEW.total_referrals IS NOT NULL THEN
    NEW.referral_count := NEW.total_referrals;
  END IF;

  -- Total earned sync
  IF NEW.total_earned IS NOT NULL AND (NEW.total_earnings IS NULL OR NEW.total_earnings = 0) THEN
    NEW.total_earnings := NEW.total_earned;
  ELSIF NEW.total_earnings IS NOT NULL THEN
    NEW.total_earned := NEW.total_earnings;
  END IF;

  -- Backfill student details from profiles if null
  IF (NEW.student_name IS NULL OR NEW.student_email IS NULL) AND NEW.user_id IS NOT NULL THEN
    SELECT full_name, email INTO NEW.student_name, NEW.student_email
    FROM public.profiles WHERE id = NEW.user_id;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_sync_campus_ambassadors ON public.campus_ambassadors;
CREATE TRIGGER trg_sync_campus_ambassadors
BEFORE INSERT OR UPDATE ON public.campus_ambassadors
FOR EACH ROW EXECUTE FUNCTION public.sync_campus_ambassador_fields();

-- 5.3 RLS update for campus_ambassadors to allow is_admin() access
DROP POLICY IF EXISTS "Staff can manage ambassadors" ON public.campus_ambassadors;
CREATE POLICY "Staff can manage ambassadors" 
  ON public.campus_ambassadors 
  FOR ALL 
  TO public 
  USING (is_admin() OR (EXISTS (SELECT 1 FROM profiles WHERE profiles.id = auth.uid() AND profiles.role = ANY (ARRAY['admin', 'super_admin']))));


-- 6. USER_ACHIEVEMENTS RLS FIX
-- Allow users to update their own achievements on upsert conflicts
DROP POLICY IF EXISTS "Users can update own achievements" ON public.user_achievements;
CREATE POLICY "Users can update own achievements" 
  ON public.user_achievements 
  FOR UPDATE 
  TO public 
  USING (auth.uid() = user_id) 
  WITH CHECK (auth.uid() = user_id);


-- 7. TRANSACTIONS RLS FIX
-- Allow users to insert transaction records for verified checkout flows
DROP POLICY IF EXISTS "Users and system can insert transactions" ON public.transactions;
CREATE POLICY "Users and system can insert transactions" 
  ON public.transactions 
  FOR INSERT 
  TO public 
  WITH CHECK ((auth.uid() = buyer_id) OR (auth.uid() = seller_id) OR is_admin() OR auth.role() = 'service_role');


-- 8. MESSAGES & CONVERSATIONS DELETE RLS FIX
-- Allow users to delete their own messages
DROP POLICY IF EXISTS "Users can delete own messages" ON public.messages;
CREATE POLICY "Users can delete own messages" 
  ON public.messages 
  FOR DELETE 
  TO public 
  USING ((auth.uid() = sender_id) OR is_admin());


-- 9. CAMPUS_REQUESTS DELETE RLS FIX
DROP POLICY IF EXISTS "Admins can delete campus requests" ON public.campus_requests;
CREATE POLICY "Admins can delete campus requests" 
  ON public.campus_requests 
  FOR DELETE 
  TO public 
  USING (is_admin());
