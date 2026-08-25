-- ==========================================================
-- PLAZA: DEALS, OFFERS, AND REVIEWS SYSTEM MIGRATION
-- ==========================================================

-- 1. Create offers table
CREATE TABLE IF NOT EXISTS public.offers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    conversation_id UUID REFERENCES public.conversations(id) ON DELETE CASCADE NOT NULL,
    listing_id UUID NOT NULL,
    listing_type TEXT NOT NULL DEFAULT 'marketplace', -- 'marketplace' or 'housing'
    buyer_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    seller_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    amount NUMERIC NOT NULL,
    counter_amount NUMERIC,
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'declined', 'countered', 'seller_confirmed', 'buyer_confirmed', 'completed', 'cancelled')),
    seller_confirmed_at TIMESTAMPTZ,
    buyer_confirmed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL,
    updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- Indexing for fast lookups
CREATE INDEX IF NOT EXISTS idx_offers_conversation_id ON public.offers(conversation_id);
CREATE INDEX IF NOT EXISTS idx_offers_listing_id ON public.offers(listing_id);
CREATE INDEX IF NOT EXISTS idx_offers_buyer_id ON public.offers(buyer_id);
CREATE INDEX IF NOT EXISTS idx_offers_seller_id ON public.offers(seller_id);

-- Enable RLS on offers
ALTER TABLE public.offers ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Users can view offers in their conversations" ON public.offers;
CREATE POLICY "Users can view offers in their conversations"
    ON public.offers FOR SELECT
    USING (auth.uid() = buyer_id OR auth.uid() = seller_id);

DROP POLICY IF EXISTS "Buyers can insert offers" ON public.offers;
CREATE POLICY "Buyers can insert offers"
    ON public.offers FOR INSERT
    WITH CHECK (auth.uid() = buyer_id);

DROP POLICY IF EXISTS "Participants can update offers" ON public.offers;
CREATE POLICY "Participants can update offers"
    ON public.offers FOR UPDATE
    USING (auth.uid() = buyer_id OR auth.uid() = seller_id);

-- 2. Create reviews table
CREATE TABLE IF NOT EXISTS public.reviews (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    deal_id UUID REFERENCES public.offers(id) ON DELETE SET NULL,
    listing_id UUID,
    listing_type TEXT DEFAULT 'marketplace',
    reviewer_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    reviewee_id UUID REFERENCES public.profiles(id) ON DELETE CASCADE NOT NULL,
    rating INTEGER NOT NULL CHECK (rating >= 1 AND rating <= 5),
    comment TEXT,
    created_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

-- Indexing for fast reviews lookups
CREATE INDEX IF NOT EXISTS idx_reviews_reviewee_id ON public.reviews(reviewee_id);
CREATE INDEX IF NOT EXISTS idx_reviews_deal_id ON public.reviews(deal_id);

-- Enable RLS on reviews
ALTER TABLE public.reviews ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Anyone can view reviews" ON public.reviews;
CREATE POLICY "Anyone can view reviews"
    ON public.reviews FOR SELECT
    USING (true);

DROP POLICY IF EXISTS "Authenticated users can create reviews" ON public.reviews;
CREATE POLICY "Authenticated users can create reviews"
    ON public.reviews FOR INSERT
    WITH CHECK (auth.uid() = reviewer_id);

-- 3. Add buyer & sale tracking columns to marketplace_listings and listings
ALTER TABLE public.marketplace_listings 
    ADD COLUMN IF NOT EXISTS buyer_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS sold_at TIMESTAMPTZ,
    ADD COLUMN IF NOT EXISTS sold_price NUMERIC;

ALTER TABLE public.listings 
    ADD COLUMN IF NOT EXISTS tenant_id UUID REFERENCES public.profiles(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS rented_at TIMESTAMPTZ;

-- Enable Realtime for offers
ALTER PUBLICATION supabase_realtime ADD TABLE public.offers;
