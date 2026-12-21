-- ==============================================================================
-- PLAZA SUPER-APP — COMPLETE ALL-IN-ONE DATABASE SETUP
-- Description: Master Schema + Security Definer Functions + Triggers +
--              Zero-Trust Row Level Security + FULAFIA Seed Data.
-- Target: Fresh Blank Database.
-- NOTE: If applying to an EXISTING project, use 00_LIVE_MIGRATION_AND_SYNC.sql instead!
-- ==============================================================================

-- ==============================================================================
-- PLAZA SUPER-APP — 01: MASTER SCHEMA DEFINITION
-- Description: Extensions, Core Tables, Foreign Keys, Constraints, and Indexes.
-- Run Order: 1 of 4 (or run 00_LIVE_MIGRATION_AND_SYNC.sql for existing databases)
-- Target: Supabase / PostgreSQL 15+
-- ==============================================================================

-- 1. EXTENSIONS
CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA extensions;
CREATE EXTENSION IF NOT EXISTS "pgcrypto" WITH SCHEMA extensions;

-- ==============================================================================
-- 2. CAMPUSES & MULTI-CAMPUS ROUTING
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.campuses (
  id          TEXT PRIMARY KEY, -- e.g. 'fulafia', 'unilag', 'futo'
  name        TEXT NOT NULL,
  code        TEXT,
  short_name  TEXT,
  state       TEXT DEFAULT 'Nasarawa',
  city        TEXT DEFAULT 'Lafia',
  latitude DOUBLE PRECISION,
  longitude DOUBLE PRECISION,
  email_domain TEXT,
  meetup_spots JSONB DEFAULT '[]'::jsonb,
  is_active   BOOLEAN DEFAULT true,
  created_at  TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.campuses ENABLE ROW LEVEL SECURITY;

-- Seed FULAFIA campus immediately so default foreign keys never fail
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

CREATE TABLE IF NOT EXISTS public.campus_requests (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id      UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  campus_name  TEXT NOT NULL,
  reason       TEXT,
  status       TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
  created_at   TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.campus_requests ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 3. PROFILES & USER ROLES
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.profiles (
  id                   UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name            TEXT NOT NULL DEFAULT '',
  email                TEXT,
  phone                TEXT,
  phone_number         TEXT,
  role                 TEXT NOT NULL DEFAULT 'user' CHECK (role IN ('student', 'landlord', 'both', 'guest', 'user', 'vendor', 'moderator', 'admin', 'super_admin')),
  user_type            TEXT DEFAULT 'user',
  is_verified          BOOLEAN NOT NULL DEFAULT false,
  is_admin BOOLEAN NOT NULL DEFAULT false,
  is_suspended BOOLEAN NOT NULL DEFAULT false,
  verification_status  TEXT NOT NULL DEFAULT 'unverified' CHECK (verification_status IN ('unverified', 'pending', 'verified', 'approved', 'rejected')),
  avatar_url           TEXT,
  bio                  TEXT DEFAULT '',
  department           TEXT DEFAULT '',
  faculty              TEXT DEFAULT '',
  level                TEXT DEFAULT '100 Level',
  campus_id            TEXT REFERENCES public.campuses(id) ON DELETE SET DEFAULT DEFAULT 'fulafia',
  created_at           TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  updated_at           TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 4. PRIVATE KYC VERIFICATION VAULT (F9 FIX - ISOLATED FROM PUBLIC PROFILES)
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

-- ==============================================================================
-- 5. HOUSING & LODGES
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.listings (
  id                    UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id              UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  user_id               UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  campus_id             TEXT REFERENCES public.campuses(id) ON DELETE CASCADE DEFAULT 'fulafia' NOT NULL,
  title TEXT NOT NULL DEFAULT '',
  description           TEXT NOT NULL DEFAULT '',
  category              TEXT DEFAULT 'self_contained',
  lodge_name            TEXT DEFAULT '',
  room_type             TEXT DEFAULT 'Self-Contain',
  rent_amount           INTEGER NOT NULL DEFAULT 0,
  rent_period           TEXT DEFAULT 'yearly',
  address               TEXT NOT NULL DEFAULT '',
  location              TEXT DEFAULT '',
  latitude              DOUBLE PRECISION DEFAULT 8.5000,
  longitude             DOUBLE PRECISION DEFAULT 8.5200,
  photos                TEXT[] DEFAULT '{}',
  video_url             TEXT,
  amenities             TEXT[] DEFAULT '{}',
  house_rules           TEXT,
  no_sudden_increment   BOOLEAN DEFAULT true,
  availability_date     DATE DEFAULT CURRENT_DATE,
  is_available          BOOLEAN DEFAULT true,
  is_verified           BOOLEAN DEFAULT false,
  is_featured           BOOLEAN DEFAULT false,
  is_boosted            BOOLEAN DEFAULT false,
  featured_until        TIMESTAMPTZ,
  boost_expires_at      TIMESTAMPTZ,
  status                TEXT DEFAULT 'active' CHECK (status IN ('active', 'pending', 'rented', 'archived', 'rejected', 'delisted')),
  views_count           INTEGER DEFAULT 0,
  tenant_id             UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at            TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  updated_at            TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.listings ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 6. STUDENT MARKETPLACE LISTINGS
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.marketplace_listings (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  seller_id         UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  buyer_id          UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  campus_id         TEXT REFERENCES public.campuses(id) ON DELETE CASCADE DEFAULT 'fulafia' NOT NULL,
  title TEXT NOT NULL DEFAULT '',
  description       TEXT NOT NULL DEFAULT '',
  category          TEXT NOT NULL DEFAULT 'phones_gadgets',
  price             INTEGER NOT NULL DEFAULT 0,
  condition         TEXT DEFAULT 'Used - Good',
  photos            TEXT[] DEFAULT '{}',
  is_available      BOOLEAN DEFAULT true,
  is_featured       BOOLEAN DEFAULT false,
  is_boosted        BOOLEAN DEFAULT false,
  featured_until    TIMESTAMPTZ,
  boost_expires_at  TIMESTAMPTZ,
  status            TEXT DEFAULT 'active' CHECK (status IN ('active', 'pending', 'sold', 'archived', 'rejected', 'delisted')),
  views_count       INTEGER DEFAULT 0,
  created_at        TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  updated_at        TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.marketplace_listings ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 7. CONVERSATIONS & CHAT MESSAGES
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.conversations (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  participant_1   UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  participant_2   UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  listing_id      TEXT,
  listing_type    TEXT DEFAULT 'marketplace',
  last_message    TEXT,
  last_message_at TIMESTAMPTZ DEFAULT NOW(),
  created_at      TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.messages (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id UUID REFERENCES public.conversations(id) ON DELETE CASCADE NOT NULL,
  sender_id       UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  content         TEXT NOT NULL,
  media_url       TEXT,
  media_type      TEXT, -- 'image', 'audio', 'doc'
  is_read         BOOLEAN DEFAULT false,
  created_at      TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 8. OFFERS & DEAL NEGOTIATIONS
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.offers (
  id                   UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  conversation_id      UUID REFERENCES public.conversations(id) ON DELETE CASCADE NOT NULL,
  listing_id           TEXT NOT NULL,
  listing_type         TEXT NOT NULL DEFAULT 'marketplace',
  buyer_id             UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  seller_id            UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  amount               NUMERIC NOT NULL,
  offer_amount         NUMERIC,
  original_price       INTEGER NOT NULL DEFAULT 0,
  counter_amount       NUMERIC,
  handover_code        TEXT,
  seller_confirmed_at  TIMESTAMPTZ,
  buyer_confirmed_at   TIMESTAMPTZ,
  status               TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'rejected', 'countered', 'completed', 'seller_confirmed', 'buyer_confirmed')),
  created_at           TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  updated_at           TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.offers ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 9. USER REVIEWS & RATINGS (reviewee_id and target_user_id both supported)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.reviews (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  deal_id         UUID REFERENCES public.offers(id) ON DELETE SET NULL,
  listing_id      TEXT,
  listing_type    TEXT DEFAULT 'marketplace',
  reviewer_id     UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  reviewee_id     UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  target_user_id  UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  rating          INTEGER NOT NULL CHECK (rating >= 1 AND rating <= 5),
  comment         TEXT DEFAULT '',
  created_at      TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.reviews ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 10. CAMPUS EVENTS & TICKETING
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.campus_events (
  id                     UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  organizer_id           UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  organizer_name         TEXT NOT NULL,
  organizer_avatar       TEXT,
  is_organizer_verified  BOOLEAN NOT NULL DEFAULT true,
  title TEXT NOT NULL DEFAULT '',
  description            TEXT NOT NULL DEFAULT '',
  category               TEXT NOT NULL DEFAULT 'other',
  venue                  TEXT NOT NULL,
  event_date             TIMESTAMPTZ NOT NULL,
  time_string            TEXT DEFAULT '4:00 PM',
  banner_url             TEXT NOT NULL DEFAULT '',
  is_free                BOOLEAN NOT NULL DEFAULT true,
  regular_price          INTEGER NOT NULL DEFAULT 0,
  vip_price              INTEGER NOT NULL DEFAULT 0,
  capacity               INTEGER NOT NULL DEFAULT 100,
  attendees_count        INTEGER NOT NULL DEFAULT 0,
  status                 TEXT NOT NULL DEFAULT 'upcoming',
  is_verified            BOOLEAN NOT NULL DEFAULT false,
  campus_id              TEXT REFERENCES public.campuses(id) ON DELETE CASCADE DEFAULT 'fulafia',
  created_at             TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.campus_events ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.campus_event_ticket_tiers (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id    UUID REFERENCES public.campus_events(id) ON DELETE CASCADE NOT NULL,
  name        TEXT NOT NULL, -- 'regular', 'vip'
  price       INTEGER NOT NULL DEFAULT 0,
  capacity    INTEGER NOT NULL DEFAULT 100,
  sold_count  INTEGER NOT NULL DEFAULT 0,
  perks       TEXT[] DEFAULT '{}',
  created_at  TIMESTAMPTZ DEFAULT NOW()
);
ALTER TABLE public.campus_event_ticket_tiers ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.event_tickets (
  id                 UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id           UUID REFERENCES public.campus_events(id) ON DELETE CASCADE NOT NULL,
  ticket_tier_id     UUID REFERENCES public.campus_event_ticket_tiers(id) ON DELETE SET NULL,
  event_title TEXT NOT NULL DEFAULT '',
  venue              TEXT NOT NULL,
  event_date         TIMESTAMPTZ NOT NULL,
  time_string        TEXT DEFAULT '4:00 PM',
  banner_url         TEXT NOT NULL DEFAULT '',
  user_id            UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  user_name          TEXT NOT NULL DEFAULT 'Student',
  ticket_type        TEXT NOT NULL DEFAULT 'regular',
  price_paid         INTEGER NOT NULL DEFAULT 0,
  ticket_code        TEXT NOT NULL UNIQUE,
  payment_reference  TEXT UNIQUE,
  payment_method     TEXT DEFAULT 'paystack',
  is_paid            BOOLEAN DEFAULT false,
  status             TEXT NOT NULL DEFAULT 'valid' CHECK (status IN ('valid', 'used', 'cancelled')),
  purchased_at       TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.event_tickets ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 11. ROOMMATE MATCHMAKING
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.roommate_requests (
  id                  UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id             UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  campus_id           TEXT REFERENCES public.campuses(id) ON DELETE CASCADE DEFAULT 'fulafia' NOT NULL,
  user_name           TEXT NOT NULL DEFAULT 'Campus Student',
  user_avatar         TEXT,
  gender              TEXT NOT NULL DEFAULT 'Any',
  department          TEXT NOT NULL DEFAULT 'General',
  level               TEXT NOT NULL DEFAULT '100 Level',
  budget              INTEGER NOT NULL DEFAULT 50000,
  preferred_location  TEXT NOT NULL DEFAULT 'Gandu',
  sleep_habit         TEXT DEFAULT 'Night Owl',
  cleanliness         TEXT DEFAULT 'Clean',
  study_habit         TEXT DEFAULT 'Library',
  smoking             BOOLEAN DEFAULT false,
  drinking            BOOLEAN DEFAULT false,
  about_me            TEXT DEFAULT '',
  status              TEXT DEFAULT 'active',
  created_at          TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.roommate_requests ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 12. ACADEMIC MATERIALS VAULT & PAST QUESTIONS
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.academic_materials (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  uploader_id     UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  campus_id       TEXT REFERENCES public.campuses(id) ON DELETE CASCADE DEFAULT 'fulafia' NOT NULL,
  title TEXT NOT NULL DEFAULT '',
  course_code     TEXT NOT NULL,
  course_title    TEXT DEFAULT '',
  faculty         TEXT DEFAULT 'Science',
  department      TEXT DEFAULT 'General',
  level           TEXT DEFAULT '100 Level',
  semester        TEXT DEFAULT '1st Semester',
  material_type   TEXT DEFAULT 'past_question',
  file_url        TEXT NOT NULL,
  file_format     TEXT DEFAULT 'PDF',
  file_size       TEXT DEFAULT '1.5 MB',
  session_year    TEXT DEFAULT '2024/2025',
  uploader_name   TEXT DEFAULT 'Student Rep',
  uploader_role   TEXT DEFAULT 'Course Rep',
  download_count  INTEGER DEFAULT 0,
  upvote_count    INTEGER DEFAULT 0,
  description     TEXT DEFAULT '',
  has_watermark   BOOLEAN DEFAULT true,
  content_text    TEXT,
  is_verified     BOOLEAN DEFAULT false,
  created_at      TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.academic_materials ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 13. USER BOOKMARKS, FAVORITES & ACHIEVEMENTS
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.collections (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  title TEXT NOT NULL DEFAULT '',
  description TEXT DEFAULT '',
  is_private  BOOLEAN DEFAULT false,
  created_at  TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.collections ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.favorites (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id       UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  listing_id    TEXT NOT NULL,
  listing_type  TEXT NOT NULL DEFAULT 'housing',
  created_at    TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  UNIQUE(user_id, listing_id)
);
ALTER TABLE public.favorites ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.user_achievements (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id      UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  badge_key    TEXT NOT NULL,
  title TEXT NOT NULL DEFAULT '',
  description  TEXT NOT NULL,
  icon_name    TEXT NOT NULL,
  unlocked_at  TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.user_achievements ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 14. CAMPUS SERVICES & STUDENT SKILLS
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.campus_services (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  provider_id       UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  campus_id         TEXT REFERENCES public.campuses(id) ON DELETE CASCADE DEFAULT 'fulafia' NOT NULL,
  title TEXT NOT NULL DEFAULT '',
  description       TEXT NOT NULL DEFAULT '',
  category          TEXT NOT NULL DEFAULT 'repair',
  starting_price    INTEGER NOT NULL DEFAULT 0,
  pricing_type      TEXT DEFAULT 'fixed',
  contact_phone     TEXT,
  contact_whatsapp  TEXT,
  photos            TEXT[] DEFAULT '{}',
  status            TEXT DEFAULT 'active',
  is_verified       BOOLEAN DEFAULT false,
  rating            DOUBLE PRECISION DEFAULT 5.0,
  created_at        TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.campus_services ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 15. CAMPUS DINING, KITCHENS & FOOD MENUS
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.kitchen_chefs (
  id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id          UUID REFERENCES public.profiles(id) ON DELETE CASCADE,
  campus_id        TEXT REFERENCES public.campuses(id) ON DELETE CASCADE DEFAULT 'fulafia' NOT NULL,
  name             TEXT NOT NULL,
  kitchen_name     TEXT,
  lodge_name       TEXT DEFAULT 'Campus Central',
  avatar_url       TEXT,
  phone_number     TEXT,
  whatsapp_number  TEXT,
  rating           DOUBLE PRECISION DEFAULT 4.8,
  reviews_count    INTEGER DEFAULT 0,
  delivery_time    TEXT DEFAULT '20-30 mins',
  delivery_fee     INTEGER DEFAULT 300,
  is_open_now      BOOLEAN DEFAULT true,
  is_open          BOOLEAN DEFAULT true,
  specialty        TEXT DEFAULT 'Local Delicacies',
  bio              TEXT DEFAULT '',
  banner_url       TEXT,
  logo_url         TEXT,
  address          TEXT,
  total_orders     INTEGER DEFAULT 0,
  created_at       TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.kitchen_chefs ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.food_items (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  kitchen_id      UUID REFERENCES public.kitchen_chefs(id) ON DELETE CASCADE,
  vendor_id       UUID REFERENCES public.kitchen_chefs(id) ON DELETE CASCADE,
  name            TEXT NOT NULL,
  title           TEXT,
  kitchen_name    TEXT DEFAULT '',
  lodge_location  TEXT DEFAULT '',
  description     TEXT DEFAULT '',
  price           INTEGER NOT NULL DEFAULT 0,
  photo_url       TEXT,
  category        TEXT NOT NULL DEFAULT 'rice',
  is_available    BOOLEAN DEFAULT true,
  prep_time       TEXT DEFAULT '20 mins',
  extra_options   JSONB DEFAULT '[]',
  created_at      TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.food_items ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 16. MODERATION, REPORTS & BLOCKLIST
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.reports (
  id                UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id       UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  reported_user_id  UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  target_id         TEXT NOT NULL,
  target_type       TEXT NOT NULL,
  reason            TEXT NOT NULL,
  details           TEXT DEFAULT '',
  status            TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'reviewed', 'resolved', 'dismissed')),
  resolution_notes  TEXT,
  resolved_by       UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  created_at        TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  resolved_at       TIMESTAMPTZ
);
ALTER TABLE public.reports ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.blocked_users (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  blocker_id  UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  blocked_id  UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  created_at  TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  UNIQUE(blocker_id, blocked_id)
);
ALTER TABLE public.blocked_users ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 17. CAMPUS ANNOUNCEMENTS (F27 FIX)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.campus_announcements (
  id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  author_id        UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  campus_id        TEXT REFERENCES public.campuses(id) ON DELETE CASCADE DEFAULT 'fulafia' NOT NULL,
  title TEXT NOT NULL DEFAULT '',
  content          TEXT NOT NULL,
  badge            TEXT DEFAULT 'ANNOUNCEMENT',
  priority         TEXT DEFAULT 'normal' CHECK (priority IN ('normal', 'high', 'urgent')),
  is_active        BOOLEAN NOT NULL DEFAULT true,
  target_audience  TEXT DEFAULT 'all',
  created_at       TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  expires_at       TIMESTAMPTZ
);
ALTER TABLE public.campus_announcements ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 18. AUDIT LOGS & STAFF INVITATIONS
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.admin_audit_logs (
  id              UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  admin_id        UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  admin_name      TEXT,
  action          TEXT NOT NULL,
  target          TEXT,
  target_user_id  UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  target_id       UUID,
  category        TEXT DEFAULT 'general',
  details         TEXT,
  campus_id       TEXT,
  ip_address      TEXT,
  created_at      TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.admin_audit_logs ENABLE ROW LEVEL SECURITY;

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
-- 19. FINANCIAL TRANSACTIONS & PAYMENTS (F18 IMMUTABLE LEDGER - ON DELETE SET NULL)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.transactions (
  id          TEXT PRIMARY KEY, -- Reference string e.g. PLZ-TX-1234
  user_id     UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  buyer_id    UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  seller_id   UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  amount      NUMERIC NOT NULL,
  currency    TEXT DEFAULT 'NGN',
  status      TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'success', 'failed', 'reversed', 'abandoned')),
  type        TEXT NOT NULL DEFAULT 'payment',
  channel     TEXT DEFAULT 'card',
  reference   TEXT UNIQUE,
  metadata    JSONB DEFAULT '{}',
  campus_id   TEXT REFERENCES public.campuses(id) ON DELETE SET DEFAULT DEFAULT 'fulafia',
  created_at  TIMESTAMPTZ DEFAULT NOW() NOT NULL,
  updated_at  TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;

CREATE TABLE IF NOT EXISTS public.payments (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reference   TEXT UNIQUE NOT NULL,
  user_id     UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
  amount      NUMERIC NOT NULL,
  status      TEXT DEFAULT 'pending',
  channel     TEXT,
  paid_at     TIMESTAMPTZ,
  metadata    JSONB DEFAULT '{}',
  created_at  TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 20. CAMPUS AMBASSADORS PROGRAM (F28 FIX)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.campus_ambassadors (
  id               UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id          UUID UNIQUE NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  campus_id        TEXT REFERENCES public.campuses(id) ON DELETE CASCADE DEFAULT 'fulafia' NOT NULL,
  referral_code    TEXT UNIQUE NOT NULL,
  commission_rate  NUMERIC NOT NULL DEFAULT 0.10 CHECK (commission_rate >= 0 AND commission_rate <= 1.0),
  total_referrals  INTEGER NOT NULL DEFAULT 0,
  total_earnings   NUMERIC NOT NULL DEFAULT 0 CHECK (total_earnings >= 0),
  pending_payout   NUMERIC NOT NULL DEFAULT 0 CHECK (pending_payout >= 0),
  status           TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'suspended', 'revoked')),
  created_at       TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.campus_ambassadors ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 21. NOTIFICATIONS ENGINE (F3 & F19 SCOPED INSERTS)
-- ==============================================================================
CREATE TABLE IF NOT EXISTS public.notifications (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
  title TEXT NOT NULL DEFAULT '',
  body        TEXT NOT NULL,
  type        TEXT DEFAULT 'general',
  data        JSONB DEFAULT '{}',
  is_read     BOOLEAN DEFAULT false,
  created_at  TIMESTAMPTZ DEFAULT NOW() NOT NULL
);
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 22. RATE LIMITS FOR SMS OTP & AUTH (F17 FIX)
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
-- 23. HIGH PERFORMANCE B-TREE INDEXES (F26 FIX - NO REDUNDANT UNIQUE INDEXES)
-- ==============================================================================
CREATE INDEX IF NOT EXISTS idx_profiles_role ON public.profiles (role);
CREATE INDEX IF NOT EXISTS idx_profiles_campus ON public.profiles (campus_id);
CREATE INDEX IF NOT EXISTS idx_profiles_verification ON public.profiles (verification_status);

CREATE INDEX IF NOT EXISTS idx_listings_owner ON public.listings (owner_id);
CREATE INDEX IF NOT EXISTS idx_listings_campus ON public.listings (campus_id);
CREATE INDEX IF NOT EXISTS idx_listings_status_created ON public.listings (status, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_marketplace_seller ON public.marketplace_listings (seller_id);
CREATE INDEX IF NOT EXISTS idx_marketplace_campus ON public.marketplace_listings (campus_id);
CREATE INDEX IF NOT EXISTS idx_marketplace_category ON public.marketplace_listings (category);
CREATE INDEX IF NOT EXISTS idx_marketplace_status ON public.marketplace_listings (status);

CREATE INDEX IF NOT EXISTS idx_conversations_participants ON public.conversations (participant_1, participant_2);
CREATE INDEX IF NOT EXISTS idx_messages_conv_created ON public.messages (conversation_id, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_offers_conversation ON public.offers (conversation_id);
CREATE INDEX IF NOT EXISTS idx_offers_buyer ON public.offers (buyer_id);
CREATE INDEX IF NOT EXISTS idx_offers_seller ON public.offers (seller_id);

CREATE INDEX IF NOT EXISTS idx_reviews_reviewee ON public.reviews (reviewee_id);

CREATE INDEX IF NOT EXISTS idx_campus_events_date ON public.campus_events (event_date);
CREATE INDEX IF NOT EXISTS idx_event_tickets_user ON public.event_tickets (user_id);
CREATE INDEX IF NOT EXISTS idx_event_tickets_event ON public.event_tickets (event_id);

CREATE INDEX IF NOT EXISTS idx_academic_materials_course ON public.academic_materials (course_code);
CREATE INDEX IF NOT EXISTS idx_academic_materials_campus ON public.academic_materials (campus_id);

CREATE INDEX IF NOT EXISTS idx_food_items_kitchen ON public.food_items (kitchen_id);
CREATE INDEX IF NOT EXISTS idx_food_items_category ON public.food_items (category);

CREATE INDEX IF NOT EXISTS idx_announcements_active ON public.campus_announcements (is_active, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_transactions_buyer ON public.transactions (buyer_id);
CREATE INDEX IF NOT EXISTS idx_transactions_user ON public.transactions (user_id);
CREATE INDEX IF NOT EXISTS idx_transactions_created ON public.transactions (created_at DESC);

CREATE INDEX IF NOT EXISTS idx_ambassadors_total_ref ON public.campus_ambassadors (total_referrals DESC);

CREATE INDEX IF NOT EXISTS idx_notifications_user_unread ON public.notifications (user_id, is_read, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_rate_limits_window ON public.rate_limits (window_start);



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



-- ==============================================================================
-- PLAZA SUPER-APP — 03: ROW LEVEL SECURITY & STORAGE HARDENING
-- Description: Zero-Trust RLS Policies, Service-Role Isolation, Immutable Ledger,
--              Scoped Notifications, and Storage Bucket Access Controls.
-- Run Order: 3 of 4 (or run 00_LIVE_MIGRATION_AND_SYNC.sql for existing databases)
-- Target: Supabase / PostgreSQL 15+
-- ==============================================================================

-- 1. ENABLE ROW LEVEL SECURITY ON ALL TABLES
ALTER TABLE public.campuses ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.campus_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_kyc ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.listings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.marketplace_listings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.conversations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.messages ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.offers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reviews ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.campus_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.campus_event_ticket_tiers ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.event_tickets ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.roommate_requests ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.academic_materials ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.collections ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.favorites ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.user_achievements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.campus_services ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.kitchen_chefs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.food_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.reports ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.blocked_users ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.campus_announcements ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_audit_logs ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.admin_invitations ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.transactions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.campus_ambassadors ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.rate_limits ENABLE ROW LEVEL SECURITY;

-- ==============================================================================
-- 2. CAMPUSES
-- ==============================================================================
DROP POLICY IF EXISTS "Public can view active campuses" ON public.campuses;
CREATE POLICY "Public can view active campuses"
  ON public.campuses FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "Admins manage campuses" ON public.campuses;
CREATE POLICY "Admins manage campuses"
  ON public.campuses FOR ALL
  USING (public.is_admin());

DROP POLICY IF EXISTS "Users submit campus requests" ON public.campus_requests;
CREATE POLICY "Users submit campus requests"
  ON public.campus_requests FOR INSERT
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users view own campus requests" ON public.campus_requests;
CREATE POLICY "Users view own campus requests"
  ON public.campus_requests FOR SELECT
  USING (auth.uid() = user_id OR public.is_admin());

-- ==============================================================================
-- 3. PROFILES
-- ==============================================================================
DROP POLICY IF EXISTS "Profiles are viewable by everyone" ON public.profiles;
CREATE POLICY "Profiles are viewable by everyone"
  ON public.profiles FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "Users insert their own profile" ON public.profiles;
CREATE POLICY "Users insert their own profile"
  ON public.profiles FOR INSERT
  WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS "Users update own profile or admins manage" ON public.profiles;
CREATE POLICY "Users update own profile or admins manage"
  ON public.profiles FOR UPDATE
  USING (auth.uid() = id OR public.is_admin())
  WITH CHECK (auth.uid() = id OR public.is_admin());

DROP POLICY IF EXISTS "Users and admins can delete profiles" ON public.profiles;
CREATE POLICY "Users and admins can delete profiles"
  ON public.profiles FOR DELETE
  USING (auth.uid() = id OR public.is_admin());

-- ==============================================================================
-- 4. PRIVATE KYC VAULT (F9 FIX)
-- ==============================================================================
DROP POLICY IF EXISTS "Users view own KYC" ON public.user_kyc;
CREATE POLICY "Users view own KYC"
  ON public.user_kyc FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users submit own KYC" ON public.user_kyc;
CREATE POLICY "Users submit own KYC"
  ON public.user_kyc FOR INSERT
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users update own KYC" ON public.user_kyc;
CREATE POLICY "Users update own KYC"
  ON public.user_kyc FOR UPDATE
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Admins view all KYC" ON public.user_kyc;
CREATE POLICY "Admins view all KYC"
  ON public.user_kyc FOR SELECT
  USING (public.is_admin());

DROP POLICY IF EXISTS "Admins update KYC status" ON public.user_kyc;
CREATE POLICY "Admins update KYC status"
  ON public.user_kyc FOR UPDATE
  USING (public.is_admin());

-- ==============================================================================
-- 5. LODGES & HOUSING LISTINGS
-- ==============================================================================
DROP POLICY IF EXISTS "Active housing viewable by public" ON public.listings;
CREATE POLICY "Active housing viewable by public"
  ON public.listings FOR SELECT
  USING (status = 'active' OR auth.uid() = owner_id OR public.is_admin());

DROP POLICY IF EXISTS "Landlords insert listings" ON public.listings;
CREATE POLICY "Landlords insert listings"
  ON public.listings FOR INSERT
  WITH CHECK (auth.uid() = owner_id);

DROP POLICY IF EXISTS "Owners and admins update listings" ON public.listings;
CREATE POLICY "Owners and admins update listings"
  ON public.listings FOR UPDATE
  USING (auth.uid() = owner_id OR auth.uid() = tenant_id OR public.is_admin())
  WITH CHECK (auth.uid() = owner_id OR auth.uid() = tenant_id OR public.is_admin());

DROP POLICY IF EXISTS "Owners and admins delete listings" ON public.listings;
CREATE POLICY "Owners and admins delete listings"
  ON public.listings FOR DELETE
  USING (auth.uid() = owner_id OR public.is_admin());

-- ==============================================================================
-- 6. MARKETPLACE LISTINGS
-- ==============================================================================
DROP POLICY IF EXISTS "Active marketplace items viewable" ON public.marketplace_listings;
CREATE POLICY "Active marketplace items viewable"
  ON public.marketplace_listings FOR SELECT
  USING (status = 'active' OR auth.uid() = seller_id OR public.is_admin());

DROP POLICY IF EXISTS "Students insert marketplace items" ON public.marketplace_listings;
CREATE POLICY "Students insert marketplace items"
  ON public.marketplace_listings FOR INSERT
  WITH CHECK (auth.uid() = seller_id);

DROP POLICY IF EXISTS "Sellers and buyers update marketplace items" ON public.marketplace_listings;
CREATE POLICY "Sellers and buyers update marketplace items"
  ON public.marketplace_listings FOR UPDATE
  USING (auth.uid() = seller_id OR auth.uid() = buyer_id OR public.is_admin())
  WITH CHECK (auth.uid() = seller_id OR auth.uid() = buyer_id OR public.is_admin());

DROP POLICY IF EXISTS "Sellers and admins delete marketplace items" ON public.marketplace_listings;
CREATE POLICY "Sellers and admins delete marketplace items"
  ON public.marketplace_listings FOR DELETE
  USING (auth.uid() = seller_id OR public.is_admin());

-- ==============================================================================
-- 7. CONVERSATIONS & CHAT (F3 FIX)
-- ==============================================================================
DROP POLICY IF EXISTS "Participants view conversations" ON public.conversations;
CREATE POLICY "Participants view conversations"
  ON public.conversations FOR SELECT
  USING (auth.uid() = participant_1 OR auth.uid() = participant_2 OR public.is_admin());

DROP POLICY IF EXISTS "Participants start conversations" ON public.conversations;
CREATE POLICY "Participants start conversations"
  ON public.conversations FOR INSERT
  WITH CHECK (auth.uid() = participant_1 OR auth.uid() = participant_2);

DROP POLICY IF EXISTS "Participants update conversations" ON public.conversations;
CREATE POLICY "Participants update conversations"
  ON public.conversations FOR UPDATE
  USING (auth.uid() = participant_1 OR auth.uid() = participant_2 OR public.is_admin());

DROP POLICY IF EXISTS "Participants view messages" ON public.messages;
CREATE POLICY "Participants view messages"
  ON public.messages FOR SELECT
  USING (
    EXISTS (
      SELECT 1 FROM public.conversations c
      WHERE c.id = messages.conversation_id
        AND (c.participant_1 = auth.uid() OR c.participant_2 = auth.uid())
    ) OR public.is_admin()
  );

DROP POLICY IF EXISTS "Participants send messages" ON public.messages;
CREATE POLICY "Participants send messages"
  ON public.messages FOR INSERT
  WITH CHECK (
    auth.uid() = sender_id
    AND EXISTS (
      SELECT 1 FROM public.conversations c
      WHERE c.id = conversation_id
        AND (c.participant_1 = auth.uid() OR c.participant_2 = auth.uid())
    )
  );

DROP POLICY IF EXISTS "Participants update message read receipts" ON public.messages;
CREATE POLICY "Participants update message read receipts"
  ON public.messages FOR UPDATE
  USING (
    EXISTS (
      SELECT 1 FROM public.conversations c
      WHERE c.id = messages.conversation_id
        AND (c.participant_1 = auth.uid() OR c.participant_2 = auth.uid())
    ) OR public.is_admin()
  );

-- ==============================================================================
-- 8. OFFERS & REVIEWS
-- ==============================================================================
DROP POLICY IF EXISTS "Participants view offers" ON public.offers;
CREATE POLICY "Participants view offers"
  ON public.offers FOR SELECT
  USING (auth.uid() = buyer_id OR auth.uid() = seller_id OR public.is_admin());

DROP POLICY IF EXISTS "Buyers create offers" ON public.offers;
CREATE POLICY "Buyers create offers"
  ON public.offers FOR INSERT
  WITH CHECK (auth.uid() = buyer_id);

DROP POLICY IF EXISTS "Participants update offers" ON public.offers;
CREATE POLICY "Participants update offers"
  ON public.offers FOR UPDATE
  USING (auth.uid() = buyer_id OR auth.uid() = seller_id OR public.is_admin());

DROP POLICY IF EXISTS "Reviews viewable by public" ON public.reviews;
CREATE POLICY "Reviews viewable by public"
  ON public.reviews FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "Students insert reviews" ON public.reviews;
CREATE POLICY "Students insert reviews"
  ON public.reviews FOR INSERT
  WITH CHECK (auth.uid() = reviewer_id);

-- ==============================================================================
-- 9. EVENTS & TICKETS (F6 FIX - CLIENT INSERTION PROHIBITED)
-- ==============================================================================
DROP POLICY IF EXISTS "Events are viewable by everyone" ON public.campus_events;
CREATE POLICY "Events are viewable by everyone"
  ON public.campus_events FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "Organizers insert events" ON public.campus_events;
CREATE POLICY "Organizers insert events"
  ON public.campus_events FOR INSERT
  WITH CHECK (auth.uid() = organizer_id OR public.is_admin());

DROP POLICY IF EXISTS "Organizers update events" ON public.campus_events;
CREATE POLICY "Organizers update events"
  ON public.campus_events FOR UPDATE
  USING (auth.uid() = organizer_id OR public.is_admin());

DROP POLICY IF EXISTS "Organizers and admins delete events" ON public.campus_events;
CREATE POLICY "Organizers and admins delete events"
  ON public.campus_events FOR DELETE
  USING (auth.uid() = organizer_id OR public.is_admin());

DROP POLICY IF EXISTS "Ticket tiers viewable by everyone" ON public.campus_event_ticket_tiers;
CREATE POLICY "Ticket tiers viewable by everyone"
  ON public.campus_event_ticket_tiers FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "Organizers manage ticket tiers" ON public.campus_event_ticket_tiers;
CREATE POLICY "Organizers manage ticket tiers"
  ON public.campus_event_ticket_tiers FOR ALL
  USING (
    public.is_admin() OR EXISTS (
      SELECT 1 FROM public.campus_events e
      WHERE e.id = campus_event_ticket_tiers.event_id AND e.organizer_id = auth.uid()
    )
  );

DROP POLICY IF EXISTS "Users view own tickets" ON public.event_tickets;
CREATE POLICY "Users view own tickets"
  ON public.event_tickets FOR SELECT
  USING (
    auth.uid() = user_id
    OR public.is_admin()
    OR EXISTS (
      SELECT 1 FROM public.campus_events e
      WHERE e.id = event_tickets.event_id AND e.organizer_id = auth.uid()
    )
  );

-- F6: Strict backend-only insertion for tickets
DROP POLICY IF EXISTS "Users can insert their own tickets." ON public.event_tickets;
DROP POLICY IF EXISTS "Users can insert event tickets." ON public.event_tickets;
DROP POLICY IF EXISTS "Users insert own tickets" ON public.event_tickets;
DROP POLICY IF EXISTS "Service role inserts tickets" ON public.event_tickets;
CREATE POLICY "Service role inserts tickets"
  ON public.event_tickets FOR INSERT
  TO service_role
  WITH CHECK (true);

DROP POLICY IF EXISTS "Admins manage tickets" ON public.event_tickets;
CREATE POLICY "Admins manage tickets"
  ON public.event_tickets FOR ALL
  USING (public.is_admin());

-- ==============================================================================
-- 10. ROOMMATES & ACADEMIC VAULT
-- ==============================================================================
DROP POLICY IF EXISTS "Roommates viewable by everyone" ON public.roommate_requests;
CREATE POLICY "Roommates viewable by everyone"
  ON public.roommate_requests FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "Users insert roommate requests" ON public.roommate_requests;
CREATE POLICY "Users insert roommate requests"
  ON public.roommate_requests FOR INSERT
  WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users update own roommate requests" ON public.roommate_requests;
CREATE POLICY "Users update own roommate requests"
  ON public.roommate_requests FOR UPDATE
  USING (auth.uid() = user_id OR public.is_admin());

DROP POLICY IF EXISTS "Users and admins delete roommate requests" ON public.roommate_requests;
CREATE POLICY "Users and admins delete roommate requests"
  ON public.roommate_requests FOR DELETE
  USING (auth.uid() = user_id OR public.is_admin());

DROP POLICY IF EXISTS "Academic materials viewable by everyone" ON public.academic_materials;
CREATE POLICY "Academic materials viewable by everyone"
  ON public.academic_materials FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "Verified students insert materials" ON public.academic_materials;
CREATE POLICY "Verified students insert materials"
  ON public.academic_materials FOR INSERT
  WITH CHECK (auth.uid() = uploader_id OR public.is_admin());

DROP POLICY IF EXISTS "Uploaders and admins update materials" ON public.academic_materials;
CREATE POLICY "Uploaders and admins update materials"
  ON public.academic_materials FOR UPDATE
  USING (auth.uid() = uploader_id OR public.is_admin());

DROP POLICY IF EXISTS "Uploaders and admins delete materials" ON public.academic_materials;
CREATE POLICY "Uploaders and admins delete materials"
  ON public.academic_materials FOR DELETE
  USING (auth.uid() = uploader_id OR public.is_admin());

-- ==============================================================================
-- 11. BOOKMARKS, FAVORITES & SERVICES
-- ==============================================================================
DROP POLICY IF EXISTS "Users manage own collections" ON public.collections;
CREATE POLICY "Users manage own collections"
  ON public.collections FOR ALL
  USING (auth.uid() = user_id OR (is_private = false AND current_setting('request.method', true) = 'GET'));

DROP POLICY IF EXISTS "Users manage own favorites" ON public.favorites;
CREATE POLICY "Users manage own favorites"
  ON public.favorites FOR ALL
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users view own achievements" ON public.user_achievements;
CREATE POLICY "Users view own achievements"
  ON public.user_achievements FOR SELECT
  USING (auth.uid() = user_id OR public.is_admin());

DROP POLICY IF EXISTS "Services viewable by everyone" ON public.campus_services;
CREATE POLICY "Services viewable by everyone"
  ON public.campus_services FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "Providers insert services" ON public.campus_services;
CREATE POLICY "Providers insert services"
  ON public.campus_services FOR INSERT
  WITH CHECK (auth.uid() = provider_id);

DROP POLICY IF EXISTS "Providers and admins manage services" ON public.campus_services;
CREATE POLICY "Providers and admins manage services"
  ON public.campus_services FOR UPDATE
  USING (auth.uid() = provider_id OR public.is_admin());

DROP POLICY IF EXISTS "Providers and admins delete services" ON public.campus_services;
CREATE POLICY "Providers and admins delete services"
  ON public.campus_services FOR DELETE
  USING (auth.uid() = provider_id OR public.is_admin());

-- ==============================================================================
-- 12. CAMPUS DINING & KITCHENS
-- ==============================================================================
DROP POLICY IF EXISTS "Kitchens viewable by everyone" ON public.kitchen_chefs;
CREATE POLICY "Kitchens viewable by everyone"
  ON public.kitchen_chefs FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "Chefs manage own kitchen" ON public.kitchen_chefs;
CREATE POLICY "Chefs manage own kitchen"
  ON public.kitchen_chefs FOR ALL
  USING (auth.uid() = user_id OR public.is_admin());

DROP POLICY IF EXISTS "Food items viewable by everyone" ON public.food_items;
CREATE POLICY "Food items viewable by everyone"
  ON public.food_items FOR SELECT
  USING (true);

DROP POLICY IF EXISTS "Chefs manage own food items" ON public.food_items;
CREATE POLICY "Chefs manage own food items"
  ON public.food_items FOR ALL
  USING (
    EXISTS (
      SELECT 1 FROM public.kitchen_chefs k
      WHERE (k.id = food_items.kitchen_id OR k.id = food_items.vendor_id)
        AND k.user_id = auth.uid()
    ) OR public.is_admin()
  );

-- ==============================================================================
-- 13. MODERATION & ANNOUNCEMENTS
-- ==============================================================================
DROP POLICY IF EXISTS "Users submit reports" ON public.reports;
CREATE POLICY "Users submit reports"
  ON public.reports FOR INSERT
  WITH CHECK (auth.uid() = reporter_id);

DROP POLICY IF EXISTS "Moderators manage reports" ON public.reports;
CREATE POLICY "Moderators manage reports"
  ON public.reports FOR ALL
  USING (public.is_moderator());

DROP POLICY IF EXISTS "Users manage blocklist" ON public.blocked_users;
CREATE POLICY "Users manage blocklist"
  ON public.blocked_users FOR ALL
  USING (auth.uid() = blocker_id);

DROP POLICY IF EXISTS "Active announcements viewable" ON public.campus_announcements;
CREATE POLICY "Active announcements viewable"
  ON public.campus_announcements FOR SELECT
  USING (is_active = true OR public.is_admin());

DROP POLICY IF EXISTS "Admins manage announcements" ON public.campus_announcements;
CREATE POLICY "Admins manage announcements"
  ON public.campus_announcements FOR ALL
  USING (public.is_admin());

DROP POLICY IF EXISTS "Admins view audit logs" ON public.admin_audit_logs;
CREATE POLICY "Admins view audit logs"
  ON public.admin_audit_logs FOR SELECT
  USING (public.is_admin());

DROP POLICY IF EXISTS "Admins insert audit logs" ON public.admin_audit_logs;
CREATE POLICY "Admins insert audit logs"
  ON public.admin_audit_logs FOR INSERT
  WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "Super admins manage staff invitations" ON public.admin_invitations;
CREATE POLICY "Super admins manage staff invitations"
  ON public.admin_invitations FOR ALL
  USING (public.is_super_admin());

-- ==============================================================================
-- 14. TRANSACTIONS & FINANCIAL LEDGER (F18 FIX - IMMUTABLE)
-- ==============================================================================
DROP POLICY IF EXISTS "Users view own transactions" ON public.transactions;
CREATE POLICY "Users view own transactions"
  ON public.transactions FOR SELECT
  USING (auth.uid() = user_id OR auth.uid() = buyer_id OR auth.uid() = seller_id);

DROP POLICY IF EXISTS "Admins read transactions" ON public.transactions;
CREATE POLICY "Admins read transactions"
  ON public.transactions FOR SELECT
  USING (public.is_admin());

DROP POLICY IF EXISTS "Service role inserts transactions" ON public.transactions;
CREATE POLICY "Service role inserts transactions"
  ON public.transactions FOR INSERT
  TO service_role
  WITH CHECK (true);

-- Explicitly NO UPDATE or DELETE on transactions -> Immutable Ledger

DROP POLICY IF EXISTS "Users view own payments" ON public.payments;
CREATE POLICY "Users view own payments"
  ON public.payments FOR SELECT
  USING (auth.uid() = user_id OR public.is_admin());

DROP POLICY IF EXISTS "Service role manages payments" ON public.payments;
CREATE POLICY "Service role manages payments"
  ON public.payments FOR ALL
  TO service_role
  USING (true)
  WITH CHECK (true);

-- ==============================================================================
-- 15. AMBASSADORS & NOTIFICATIONS (F19 & F17 FIXES)
-- ==============================================================================
DROP POLICY IF EXISTS "Ambassadors view own stats" ON public.campus_ambassadors;
CREATE POLICY "Ambassadors view own stats"
  ON public.campus_ambassadors FOR SELECT
  USING (auth.uid() = user_id OR public.is_admin());

DROP POLICY IF EXISTS "Staff manage ambassadors" ON public.campus_ambassadors;
CREATE POLICY "Staff manage ambassadors"
  ON public.campus_ambassadors FOR ALL
  USING (public.is_admin());

-- F19: Scoped Notifications
DROP POLICY IF EXISTS "Users read own notifications" ON public.notifications;
CREATE POLICY "Users read own notifications"
  ON public.notifications FOR SELECT
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users update own notification read state" ON public.notifications;
CREATE POLICY "Users update own notification read state"
  ON public.notifications FOR UPDATE
  USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Service role inserts notifications" ON public.notifications;
CREATE POLICY "Service role inserts notifications"
  ON public.notifications FOR INSERT
  TO service_role
  WITH CHECK (true);

-- F17: Rate Limits Table Isolation (Service Role Only)
DROP POLICY IF EXISTS "Service role manages rate limits" ON public.rate_limits;
CREATE POLICY "Service role manages rate limits"
  ON public.rate_limits FOR ALL
  TO service_role
  USING (true)
  WITH CHECK (true);

-- ==============================================================================
-- 16. STORAGE BUCKETS & POLICIES (F10 & F16 FIXES)
-- ==============================================================================
INSERT INTO storage.buckets (id, name, public)
VALUES
  ('verification-docs', 'verification-docs', false),
  ('chat-media', 'chat-media', false),
  ('listing-photos', 'listing-photos', true),
  ('academic-vault', 'academic-vault', true),
  ('avatars', 'avatars', true)
ON CONFLICT (id) DO UPDATE SET
  public = EXCLUDED.public;

-- F10: verification-docs upload policy with folder path ownership check
DROP POLICY IF EXISTS "Users upload own KYC documents" ON storage.objects;
CREATE POLICY "Users upload own KYC documents"
  ON storage.objects FOR INSERT
  WITH CHECK (
    bucket_id = 'verification-docs'
    AND auth.uid()::text = (storage.foldername(name))[1]
  );

DROP POLICY IF EXISTS "Users view own KYC documents" ON storage.objects;
CREATE POLICY "Users view own KYC documents"
  ON storage.objects FOR SELECT
  USING (
    bucket_id = 'verification-docs'
    AND (
      auth.uid()::text = (storage.foldername(name))[1]
      OR public.is_admin()
    )
  );

-- F16: chat-media authenticated access
DROP POLICY IF EXISTS "Authenticated users upload chat media" ON storage.objects;
CREATE POLICY "Authenticated users upload chat media"
  ON storage.objects FOR INSERT
  WITH CHECK (
    bucket_id = 'chat-media'
    AND auth.role() = 'authenticated'
  );

DROP POLICY IF EXISTS "Authenticated users read chat media" ON storage.objects;
CREATE POLICY "Authenticated users read chat media"
  ON storage.objects FOR SELECT
  USING (
    bucket_id = 'chat-media'
    AND auth.role() = 'authenticated'
  );

-- Public buckets (listing-photos, academic-vault, avatars)
DROP POLICY IF EXISTS "Public view for media assets" ON storage.objects;
CREATE POLICY "Public view for media assets"
  ON storage.objects FOR SELECT
  USING (bucket_id IN ('listing-photos', 'academic-vault', 'avatars'));

DROP POLICY IF EXISTS "Authenticated users upload media assets" ON storage.objects;
CREATE POLICY "Authenticated users upload media assets"
  ON storage.objects FOR INSERT
  WITH CHECK (
    bucket_id IN ('listing-photos', 'academic-vault', 'avatars')
    AND auth.role() = 'authenticated'
  );

-- ==============================================================================
-- 17. SUPABASE REALTIME REPLICATION PUBLICATION
-- ==============================================================================
DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;
EXCEPTION WHEN OTHERS THEN NULL;
END $$;

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.conversations;
EXCEPTION WHEN OTHERS THEN NULL;
END $$;

DO $$
BEGIN
  ALTER PUBLICATION supabase_realtime ADD TABLE public.campus_announcements;
EXCEPTION WHEN OTHERS THEN NULL;
END $$;



-- ==============================================================================
-- PLAZA SUPER-APP — 04: FULAFIA CAMPUS SEED DATA
-- Description: Baseline Campus Definition, Verified Academic Past Questions,
--              Campus Kitchens & Dining Menus, and Sample Verified Lodges.
-- Run Order: 4 of 4 (or run 00_COMPLETE_ALL_IN_ONE.sql)
-- Target: Supabase / PostgreSQL 15+
-- ==============================================================================

-- ==============================================================================
-- 1. SEED CAMPUSES
-- ==============================================================================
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
-- 2. SEED VERIFIED ACADEMIC PAST QUESTIONS & REVISION PACKS
-- ==============================================================================
INSERT INTO public.academic_materials (
  id,
  course_code,
  course_title,
  faculty,
  department,
  campus_id,
  level,
  material_type,
  file_url,
  file_format,
  file_size,
  session_year,
  semester,
  uploader_name,
  uploader_role,
  download_count,
  upvote_count,
  description,
  has_watermark,
  is_verified,
  created_at
) VALUES
(
  'a1111111-0001-4000-8000-000000000001',
  'GST 111',
  'Philosophy, Logic and Human Existence',
  'Arts & Humanities',
  'General Studies Division',
  'fulafia',
  '100 Level',
  'pastQuestion',
  'https://images.unsplash.com/photo-1544716278-ca5e3f4abd8c?auto=format&fit=crop&w=800&q=80',
  'PDF',
  '1.4 MB',
  '2023/2024',
  'First Semester',
  'Plaza Academic Team',
  'Admin',
  142,
  38,
  'Official FULAFIA Past Questions for GST 111 (Philosophy, Logic and Human Existence). Covers deductive reasoning, informal fallacies, African philosophy, and logic symbols with verified review notes.',
  true,
  true,
  NOW() - INTERVAL '5 days'
),
(
  'a1111111-0002-4000-8000-000000000002',
  'GST 112',
  'Communication in English I',
  'Arts & Humanities',
  'General Studies Division',
  'fulafia',
  '100 Level',
  'pastQuestion',
  'https://images.unsplash.com/photo-1456513080510-7bf3a84b82f8?auto=format&fit=crop&w=800&q=80',
  'PDF',
  '2.1 MB',
  '2023/2024',
  'First Semester',
  'Faculty Course Rep',
  'Course Rep',
  210,
  64,
  'Comprehensive 5-Year Past Questions Compilation with Model Answers for GST 112. Includes Concord, Lexis & Structure, Essay Writing mechanics, and Common Grammatical Pitfalls for exams.',
  true,
  true,
  NOW() - INTERVAL '4 days'
),
(
  'a1111111-0003-4000-8000-000000000003',
  'MTH 111',
  'General Mathematics I (Algebra & Trigonometry)',
  'Science',
  'Mathematics',
  'fulafia',
  '100 Level',
  'pastQuestion',
  'https://images.unsplash.com/photo-1509228468518-180dd4864904?auto=format&fit=crop&w=800&q=80',
  'PDF',
  '3.8 MB',
  '2023/2024',
  'First Semester',
  'NAMS Academic Board',
  'Admin',
  315,
  89,
  'Step-by-step solved Past Questions for MTH 111. Covers Quadratic Equations, Mathematical Induction, Binomial Theorem, Matrices & Determinants, Partial Fractions, and De Moivre''s Theorem.',
  true,
  true,
  NOW() - INTERVAL '3 days'
),
(
  'a1111111-0004-4000-8000-000000000004',
  'CHM 111',
  'General Chemistry I (Physical & Inorganic)',
  'Science',
  'Chemistry',
  'fulafia',
  '100 Level',
  'pastQuestion',
  'https://images.unsplash.com/photo-1532094349884-543bc11b234d?auto=format&fit=crop&w=800&q=80',
  'PDF',
  '2.9 MB',
  '2023/2024',
  'First Semester',
  'FACS Academic Unit',
  'Course Rep',
  188,
  45,
  'Past examination question bank for CHM 111: Stoichiometry, Gas Laws, Atomic Structure, Periodic Trends, Chemical Bonding, and Thermodynamics with clear equation derivations.',
  true,
  true,
  NOW() - INTERVAL '2 days'
),
(
  'a1111111-0005-4000-8000-000000000005',
  'PHY 111',
  'General Physics I (Mechanics & Properties of Matter)',
  'Science',
  'Physics',
  'fulafia',
  '100 Level',
  'pastQuestion',
  'https://images.unsplash.com/photo-1636466497217-26a8cbeaf0aa?auto=format&fit=crop&w=800&q=80',
  'PDF',
  '4.2 MB',
  '2023/2024',
  'First Semester',
  'Physics Dept Rep',
  'Course Rep',
  240,
  71,
  'Standard solved exam questions on Vectors, Linear & Circular Motion, Gravitation, Work, Energy & Power, Elasticity, Surface Tension, and Fluid Dynamics.',
  true,
  true,
  NOW() - INTERVAL '1 day'
),
(
  'a1111111-0006-4000-8000-000000000006',
  'GST 113',
  'Nigerian Peoples and Culture',
  'Social Sciences',
  'General Studies Division',
  'fulafia',
  '100 Level',
  'summaryNotes',
  'https://images.unsplash.com/photo-1497633762265-9d179a990aa6?auto=format&fit=crop&w=800&q=80',
  'PDF',
  '1.8 MB',
  '2023/2024',
  'First Semester',
  'Student Union Academic Desk',
  'Admin',
  175,
  52,
  'High-yield revision notes and objective exam practice questions covering the pre-colonial history, ethnic configurations, traditional institutions, and socio-cultural evolution of Nigeria.',
  true,
  true,
  NOW()
)
ON CONFLICT (id) DO UPDATE SET
  course_code = EXCLUDED.course_code,
  course_title = EXCLUDED.course_title,
  file_url = EXCLUDED.file_url,
  is_verified = EXCLUDED.is_verified;

-- ==============================================================================
-- 3. SEED CAMPUS DINING, KITCHENS & FOOD MENUS
-- ==============================================================================
INSERT INTO public.kitchen_chefs (
  id,
  name,
  kitchen_name,
  lodge_name,
  avatar_url,
  phone_number,
  whatsapp_number,
  rating,
  reviews_count,
  delivery_time,
  delivery_fee,
  is_open_now,
  is_open,
  specialty,
  bio,
  campus_id,
  created_at
) VALUES
(
  'c1a00001-0000-4000-b000-000000000001',
  'Mama Put Gandu',
  'Mama Put Gandu',
  'Gandu Junction',
  'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=400&q=80',
  '08031234567',
  '08031234567',
  4.9,
  86,
  '15-25 mins',
  250,
  true,
  true,
  'Swallow, Soups & Jollof',
  'Fresh, hot home-cooked meals delivered across all Gandu student lodges. Generous student portions guaranteed.',
  'fulafia',
  NOW()
),
(
  'c1a00001-0000-4000-b000-000000000002',
  'Campus Bites & Grills',
  'Campus Bites & Grills',
  'Behind College of Medicine',
  'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?auto=format&fit=crop&w=400&q=80',
  '08059876543',
  '08059876543',
  4.7,
  54,
  '20-30 mins',
  300,
  true,
  true,
  'Sharwama, Grills & Fast Bites',
  'Crispy chicken, beef shawarma, grilled fish, seasoned fries and chilled fresh fruit smoothies.',
  'fulafia',
  NOW()
),
(
  'c1a00001-0000-4000-b000-000000000003',
  'Royal Treat Catering',
  'Royal Treat Catering',
  'Maraba Akunza',
  'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?auto=format&fit=crop&w=400&q=80',
  '08123456789',
  '08123456789',
  4.8,
  42,
  '20-35 mins',
  300,
  true,
  true,
  'Fried Rice, Pasta & Chicken',
  'Smoky party jollof rice, special fried rice, spicy stir-fry spaghetti, and peppered chicken wings.',
  'fulafia',
  NOW()
)
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name,
  rating = EXCLUDED.rating,
  is_open_now = EXCLUDED.is_open_now;

-- Seed Food Menu Items
INSERT INTO public.food_items (
  id,
  kitchen_id,
  vendor_id,
  name,
  title,
  kitchen_name,
  lodge_location,
  description,
  price,
  photo_url,
  category,
  is_available,
  prep_time,
  created_at
) VALUES
(
  'f1a00001-0000-4000-c000-000000000001',
  'c1a00001-0000-4000-b000-000000000001',
  'c1a00001-0000-4000-b000-000000000001',
  'Smoky Jollof Rice & Fried Chicken',
  'Smoky Jollof Rice & Fried Chicken',
  'Mama Put Gandu',
  'Gandu Junction',
  'Signature party-style firewood jollof rice served with fried plantain (dodo) and seasoned chicken quarter.',
  1800,
  'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=800&q=80',
  'rice',
  true,
  '15 mins',
  NOW()
),
(
  'f1a00001-0000-4000-c000-000000000002',
  'c1a00001-0000-4000-b000-000000000001',
  'c1a00001-0000-4000-b000-000000000001',
  'Pounded Yam & Rich Egusi Soup',
  'Pounded Yam & Rich Egusi Soup',
  'Mama Put Gandu',
  'Gandu Junction',
  'Steaming smooth pounded yam served with thick egusi soup, stockfish, cow leg, and tender beef.',
  2200,
  'https://images.unsplash.com/photo-1512058564366-18510be2db19?auto=format&fit=crop&w=800&q=80',
  'swallow',
  true,
  '20 mins',
  NOW()
),
(
  'f1a00001-0000-4000-c000-000000000003',
  'c1a00001-0000-4000-b000-000000000002',
  'c1a00001-0000-4000-b000-000000000002',
  'Double Sausage Chicken Shawarma',
  'Double Sausage Chicken Shawarma',
  'Campus Bites & Grills',
  'Behind College of Medicine',
  'Juicy grilled shredded chicken wrapped with two frankfurter sausages, fresh cabbage, and spicy cream.',
  2000,
  'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?auto=format&fit=crop&w=800&q=80',
  'fast_food',
  true,
  '10 mins',
  NOW()
),
(
  'f1a00001-0000-4000-c000-000000000004',
  'c1a00001-0000-4000-b000-000000000003',
  'c1a00001-0000-4000-b000-000000000003',
  'Special Fried Rice & Peppered Turkey',
  'Special Fried Rice & Peppered Turkey',
  'Royal Treat Catering',
  'Maraba Akunza',
  'Sweet corn and green pea seasoned fried rice served with coleslaw and a crispy peppered turkey wing.',
  2500,
  'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?auto=format&fit=crop&w=800&q=80',
  'rice',
  true,
  '20 mins',
  NOW()
)
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name,
  price = EXCLUDED.price,
  is_available = EXCLUDED.is_available;

-- ==============================================================================
-- 4. SEED SAMPLE VERIFIED LODGES (ATTACHED SAFELY TO FIRST ADMIN/USER)
-- ==============================================================================
DO $$
DECLARE
  v_landlord_id UUID;
BEGIN
  -- Find an existing user or admin to own the sample lodges
  SELECT id INTO v_landlord_id
  FROM public.profiles
  ORDER BY created_at ASC
  LIMIT 1;

  -- Only seed sample lodges if at least one profile exists in the database
  IF v_landlord_id IS NOT NULL THEN
    INSERT INTO public.listings (
      id, owner_id, user_id, title, description, category, lodge_name, room_type,
      rent_amount, rent_period, address, location, latitude, longitude,
      amenities, house_rules, no_sudden_increment, is_available, is_verified, is_featured,
      campus_id, status, created_at, updated_at
    ) VALUES
    (
      'e1a00001-0000-4000-a000-000000000001',
      v_landlord_id,
      v_landlord_id,
      'Crown Villa Executive Self-Contain',
      'Newly finished executive self-contain in the heart of Gandu Student Village. Features personal prepaid meter, constant borehole water with overhead tanks, fully tiled floors, private kitchenette, and secured perimeter fencing with gate security guard.',
      'self_contained',
      'Crown Villa',
      'Self-Contain',
      160000,
      'yearly',
      'Gandu Student Village, Near Transformer',
      'Gandu Village',
      8.5015,
      8.5182,
      ARRAY['Borehole Water', 'Prepaid Meter', 'Security Guard', 'Tiled Floor', 'Ensuite Bathroom', 'Fenced Compound'],
      'Gate closes at 10:30 PM. No loud noise after 11 PM. Clean your corridor section.',
      true,
      true,
      true,
      true,
      'fulafia',
      'active',
      NOW(),
      NOW()
    ),
    (
      'e1a00001-0000-4000-a000-000000000002',
      v_landlord_id,
      v_landlord_id,
      'Al-Haqq Student Residence',
      'Spacious self-contain room in a calm, serene study environment behind Gandu Central Mosque. Well-aerated room with ceiling fan, running tap water, clean soakaway, and personal bathroom. Close to campus walking paths.',
      'self_contained',
      'Al-Haqq Residence',
      'Self-Contain',
      140000,
      'yearly',
      'Behind Gandu Central Mosque, Gandu',
      'Gandu Central',
      8.5008,
      8.5175,
      ARRAY['Borehole Water', 'Tiled Floor', 'Ceiling Fan', 'Ensuite Bathroom', 'Well Ventilated'],
      'Peaceful study environment. Respect neighboring tenants.',
      true,
      true,
      true,
      false,
      'fulafia',
      'active',
      NOW(),
      NOW()
    ),
    (
      'e1a00001-0000-4000-a000-000000000003',
      v_landlord_id,
      v_landlord_id,
      'Peace Lodge Single Room',
      'Affordable, well-maintained single room in Maraba Akunza. Less than 7 minutes walking distance to FULAFIA Permanent Site gate. Water running 24/7 with a backup generator for pumping.',
      'single_room',
      'Peace Lodge',
      'Single Room',
      90000,
      'yearly',
      'Maraba Akunza, Near Campus Gate',
      'Maraba Akunza',
      8.4980,
      8.5150,
      ARRAY['24/7 Water', 'Backup Pumping Generator', 'Paved Yard', 'Close to Campus Gate'],
      'Payment receipts issued immediately. No subletting without approval.',
      true,
      true,
      true,
      true,
      'fulafia',
      'active',
      NOW(),
      NOW()
    )
    ON CONFLICT (id) DO UPDATE SET
      title = EXCLUDED.title,
      rent_amount = EXCLUDED.rent_amount,
      is_available = EXCLUDED.is_available;
  END IF;
END $$;
