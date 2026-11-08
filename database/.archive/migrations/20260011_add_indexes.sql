-- ==============================================================================
-- FIX F26 — Add Missing Foreign Key and Query Optimization B-tree Indexes
-- Migration: 20260011_add_indexes.sql
--
-- Adds high-cardinality B-tree indexes for critical joins, FK lookups,
-- and pagination queries across offers, reviews, transactions, food items,
-- messages, and event tickets.
-- ==============================================================================

-- 1. Offers & Negotiations
CREATE INDEX IF NOT EXISTS idx_offers_listing_id ON public.offers (listing_id);
CREATE INDEX IF NOT EXISTS idx_offers_buyer_id ON public.offers (buyer_id);
CREATE INDEX IF NOT EXISTS idx_offers_conversation_id ON public.offers (conversation_id);

-- 2. Reviews
CREATE INDEX IF NOT EXISTS idx_reviews_listing_id ON public.reviews (listing_id);
CREATE INDEX IF NOT EXISTS idx_reviews_reviewer_id ON public.reviews (reviewer_id);

-- 3. Transactions / Financial Ledger
CREATE INDEX IF NOT EXISTS idx_transactions_user_id ON public.transactions (user_id);
CREATE INDEX IF NOT EXISTS idx_transactions_created_at ON public.transactions (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_transactions_status ON public.transactions (status);

-- 4. Food & Kitchens
CREATE INDEX IF NOT EXISTS idx_food_items_vendor_id ON public.food_items (vendor_id);
CREATE INDEX IF NOT EXISTS idx_food_items_category ON public.food_items (category);

-- 5. Chat Messages (Pagination and history fetching)
CREATE INDEX IF NOT EXISTS idx_messages_conversation_id_created
  ON public.messages (conversation_id, created_at DESC);

-- 6. Event Tickets
CREATE INDEX IF NOT EXISTS idx_event_tickets_user_id ON public.event_tickets (user_id);
CREATE INDEX IF NOT EXISTS idx_event_tickets_event_id ON public.event_tickets (event_id);
CREATE INDEX IF NOT EXISTS idx_event_tickets_payment_ref ON public.event_tickets (payment_reference);

-- 7. Listings Search and Filters
CREATE INDEX IF NOT EXISTS idx_listings_user_id ON public.listings (user_id);
CREATE INDEX IF NOT EXISTS idx_listings_status_created ON public.listings (status, created_at DESC);
