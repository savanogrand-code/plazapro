-- ==============================================================================
-- PLAZA PRO — PROMOTE TO SUPER ADMIN & ALLOW SERVICE ROLE UPDATES (FIXED)
-- ==============================================================================

-- 1. Temporarily disable the protection trigger so the migration update succeeds
ALTER TABLE public.profiles DISABLE TRIGGER trg_protect_profile_roles;

-- 2. Expand role check constraint to include super_admin and moderator
ALTER TABLE public.profiles DROP CONSTRAINT IF EXISTS profiles_role_check;
ALTER TABLE public.profiles ADD CONSTRAINT profiles_role_check 
  CHECK (role IN ('student', 'landlord', 'both', 'admin', 'super_admin', 'moderator'));

-- 3. Promote Savano Grand to Super Admin
UPDATE public.profiles
SET 
  role = 'super_admin',
  is_admin = true
WHERE id = '51276123-3c57-4bdb-82a2-4450d7b503b4';

-- 4. Update is_admin() to include super_admin and moderator
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS BOOLEAN
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
STABLE
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.profiles
    WHERE id = auth.uid()
      AND (role IN ('admin', 'super_admin', 'moderator') OR is_admin = true)
  );
$$;

-- 5. Re-create protect_profile_roles with exemptions for postgres, supabase_admin, and service_role
CREATE OR REPLACE FUNCTION public.protect_profile_roles()
RETURNS TRIGGER AS $$
BEGIN
  -- Direct SQL Editor sessions (postgres role) and service_role API keys bypass this trigger
  IF current_user IN ('postgres', 'supabase_admin') OR auth.role() = 'service_role' THEN
    RETURN NEW;
  END IF;

  IF (
    (NEW.is_admin IS DISTINCT FROM OLD.is_admin) OR 
    (NEW.role IS DISTINCT FROM OLD.role AND NEW.role IN ('admin', 'super_admin', 'moderator')) OR 
    (NEW.is_verified IS DISTINCT FROM OLD.is_verified)
  ) THEN
    IF NOT public.is_admin() THEN
      RAISE EXCEPTION 'Security Violation: Only existing platform administrators can modify administrative privileges, admin roles, or verification status.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 6. Re-enable the protection trigger
ALTER TABLE public.profiles ENABLE TRIGGER trg_protect_profile_roles;
