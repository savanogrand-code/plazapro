-- ==============================================================================
-- PLAZA ARCHITECTURAL HARDENING & PERFORMANCE MIGRATION
-- Run this in Supabase SQL Editor. Fully idempotent and safe to re-run.
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 1. SECURITY: PREVENT PRIVILEGE ESCALATION TO ADMIN
-- ------------------------------------------------------------------------------
-- Prevents standard users from modifying is_admin, role, or is_verified on their own profiles.
CREATE OR REPLACE FUNCTION public.protect_profile_roles()
RETURNS TRIGGER AS $$
BEGIN
  -- If user is updating their own profile or any profile
  IF (
    (NEW.is_admin IS DISTINCT FROM OLD.is_admin) OR 
    (NEW.role IS DISTINCT FROM OLD.role AND NEW.role = 'admin') OR 
    (NEW.is_verified IS DISTINCT FROM OLD.is_verified)
  ) THEN
    IF NOT public.is_admin() THEN
      RAISE EXCEPTION 'Security Violation: Only existing platform administrators can modify administrative privileges, admin roles, or verification status.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS trg_protect_profile_roles ON public.profiles;
CREATE TRIGGER trg_protect_profile_roles
  BEFORE UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.protect_profile_roles();


-- ------------------------------------------------------------------------------
-- 2. CHAT SCALABILITY: DENORMALIZED CONVERSATION METADATA TRIGGER
-- ------------------------------------------------------------------------------
-- Adds last_message preview to conversations to eliminate N+1 full-table message queries.
ALTER TABLE public.conversations 
  ADD COLUMN IF NOT EXISTS last_message_text TEXT,
  ADD COLUMN IF NOT EXISTS last_message_sender_id UUID;

CREATE OR REPLACE FUNCTION public.on_new_message_update_conversation()
RETURNS TRIGGER AS $$
BEGIN
  UPDATE public.conversations
  SET last_message_at = NEW.created_at,
      last_message_text = SUBSTRING(NEW.content FROM 1 FOR 120),
      last_message_sender_id = NEW.sender_id
  WHERE id = NEW.conversation_id;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS trg_update_conversation_last_message ON public.messages;
CREATE TRIGGER trg_update_conversation_last_message
  AFTER INSERT ON public.messages
  FOR EACH ROW EXECUTE FUNCTION public.on_new_message_update_conversation();


-- ------------------------------------------------------------------------------
-- 3. ESSENTIAL PERFORMANCE INDEXES
-- ------------------------------------------------------------------------------

-- Chat & Messaging Indexes (Eliminates full table scans on chat load)
CREATE INDEX IF NOT EXISTS idx_messages_conv_created 
  ON public.messages(conversation_id, created_at ASC);

CREATE INDEX IF NOT EXISTS idx_messages_unread 
  ON public.messages(conversation_id, is_read) 
  WHERE is_read = false;

CREATE INDEX IF NOT EXISTS idx_conversations_p1 
  ON public.conversations(participant_1, last_message_at DESC);

CREATE INDEX IF NOT EXISTS idx_conversations_p2 
  ON public.conversations(participant_2, last_message_at DESC);

-- Housing Listings Indexes
CREATE INDEX IF NOT EXISTS idx_listings_active_created 
  ON public.listings(status, created_at DESC) 
  WHERE status = 'active';

CREATE INDEX IF NOT EXISTS idx_listings_owner 
  ON public.listings(owner_id);

CREATE INDEX IF NOT EXISTS idx_listings_category 
  ON public.listings(category);

-- Marketplace Listings Indexes
CREATE INDEX IF NOT EXISTS idx_market_active_created 
  ON public.marketplace_listings(status, created_at DESC) 
  WHERE status = 'active';

CREATE INDEX IF NOT EXISTS idx_market_seller 
  ON public.marketplace_listings(seller_id);

CREATE INDEX IF NOT EXISTS idx_market_category 
  ON public.marketplace_listings(category);

-- Campus Events Indexes
CREATE INDEX IF NOT EXISTS idx_campus_events_status_date 
  ON public.campus_events(status, event_date ASC) 
  WHERE status = 'active';

CREATE INDEX IF NOT EXISTS idx_event_tickets_user 
  ON public.event_tickets(user_id);

CREATE INDEX IF NOT EXISTS idx_event_tickets_event 
  ON public.event_tickets(event_id);

-- Academics Indexes
CREATE INDEX IF NOT EXISTS idx_academic_materials_filter 
  ON public.academic_materials(faculty, level, department);

CREATE INDEX IF NOT EXISTS idx_academic_materials_downloads 
  ON public.academic_materials(download_count DESC);

-- Services & Roommates Indexes
CREATE INDEX IF NOT EXISTS idx_services_category 
  ON public.campus_services(category, status);

CREATE INDEX IF NOT EXISTS idx_roommates_status 
  ON public.roommate_requests(status, created_at DESC);

-- Reports & Moderation Indexes
CREATE INDEX IF NOT EXISTS idx_reports_status 
  ON public.reports(status, created_at DESC);


-- ------------------------------------------------------------------------------
-- 4. SCHEMA DRIFT & COLUMN COMPATIBILITY FIXES
-- ------------------------------------------------------------------------------

-- Ensure profiles has both 'phone' and 'phone_number' synced
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='phone_number') THEN
    ALTER TABLE public.profiles ADD COLUMN phone_number TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='profiles' AND column_name='phone') THEN
    ALTER TABLE public.profiles ADD COLUMN phone TEXT;
  END IF;
END $$;

-- Keep phone and phone_number in sync automatically
CREATE OR REPLACE FUNCTION public.sync_profile_phone()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.phone_number IS NOT NULL AND NEW.phone IS NULL THEN
    NEW.phone = NEW.phone_number;
  ELSIF NEW.phone IS NOT NULL AND NEW.phone_number IS NULL THEN
    NEW.phone_number = NEW.phone;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_sync_profile_phone ON public.profiles;
CREATE TRIGGER trg_sync_profile_phone
  BEFORE INSERT OR UPDATE ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.sync_profile_phone();

-- Ensure reports table supports polymorphic reporting and legacy listing reporting
DO $$ 
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='reports' AND column_name='target_id') THEN
    ALTER TABLE public.reports ADD COLUMN target_id TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='reports' AND column_name='target_type') THEN
    ALTER TABLE public.reports ADD COLUMN target_type TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='reports' AND column_name='listing_id') THEN
    ALTER TABLE public.reports ADD COLUMN listing_id TEXT;
  END IF;
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_name='reports' AND column_name='listing_type') THEN
    ALTER TABLE public.reports ADD COLUMN listing_type TEXT;
  END IF;
END $$;

-- Auto-populate target_id/type from listing_id/type if either is provided
CREATE OR REPLACE FUNCTION public.sync_reports_columns()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.listing_id IS NOT NULL AND NEW.target_id IS NULL THEN
    NEW.target_id = NEW.listing_id;
  END IF;
  IF NEW.listing_type IS NOT NULL AND NEW.target_type IS NULL THEN
    NEW.target_type = NEW.listing_type;
  END IF;
  IF NEW.target_id IS NOT NULL AND NEW.listing_id IS NULL THEN
    NEW.listing_id = NEW.target_id;
  END IF;
  IF NEW.target_type IS NOT NULL AND NEW.listing_type IS NULL THEN
    NEW.listing_type = NEW.target_type;
  END IF;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_sync_reports_columns ON public.reports;
CREATE TRIGGER trg_sync_reports_columns
  BEFORE INSERT OR UPDATE ON public.reports
  FOR EACH ROW EXECUTE FUNCTION public.sync_reports_columns();


-- ------------------------------------------------------------------------------
-- 5. HIGH-SPEED ADMIN METRICS RPC (Eliminates table-dump client parsing)
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.get_admin_dashboard_metrics()
RETURNS JSON
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_users INT;
  v_verified INT;
  v_landlords INT;
  v_housing INT;
  v_market INT;
  v_reports INT;
  v_verifications INT;
BEGIN
  IF NOT public.is_admin() THEN
    RAISE EXCEPTION 'Access Denied: Admins only.';
  END IF;

  SELECT count(*) INTO v_users FROM public.profiles;
  SELECT count(*) INTO v_verified FROM public.profiles WHERE is_verified = true;
  SELECT count(*) INTO v_landlords FROM public.profiles WHERE role IN ('landlord', 'both');
  SELECT count(*) INTO v_housing FROM public.listings WHERE status = 'active';
  SELECT count(*) INTO v_market FROM public.marketplace_listings WHERE status = 'active';
  SELECT count(*) INTO v_reports FROM public.reports WHERE status = 'pending';
  SELECT count(*) INTO v_verifications FROM public.profiles WHERE verification_status = 'pending';

  RETURN json_build_object(
    'total_users', v_users,
    'verified_students', v_verified,
    'total_landlords', v_landlords,
    'active_housing_listings', v_housing,
    'active_market_listings', v_market,
    'open_reports', v_reports,
    'pending_verifications', v_verifications,
    'total_listings', v_housing + v_market
  );
END;
$$;
