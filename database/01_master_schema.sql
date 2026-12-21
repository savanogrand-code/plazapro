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
