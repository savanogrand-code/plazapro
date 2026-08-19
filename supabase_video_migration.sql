-- ==============================================================================
-- PLAZA HOUSING VIDEO TOUR MIGRATION
-- Run this in your Supabase SQL Editor to enable video tours for housing listings
-- ==============================================================================

-- 1. Add video_url column to listings table if it doesn't already exist
ALTER TABLE public.listings 
ADD COLUMN IF NOT EXISTS video_url TEXT;

-- 2. Comment on column
COMMENT ON COLUMN public.listings.video_url IS 'Streaming URL for Cloudinary video walkthrough tour';

-- 3. Verify
SELECT column_name, data_type 
FROM information_schema.columns 
WHERE table_name = 'listings' AND column_name = 'video_url';
