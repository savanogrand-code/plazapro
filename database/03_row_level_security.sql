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
