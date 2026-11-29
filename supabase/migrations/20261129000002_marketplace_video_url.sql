-- ==============================================================================
-- PLAZA SUPER-APP — OPTIONAL VIDEO URL FOR MARKETPLACE LISTINGS
-- Migration: 20261129000002_marketplace_video_url.sql
-- Adds optional video_url column to public.marketplace_listings.
-- ==============================================================================

ALTER TABLE public.marketplace_listings
  ADD COLUMN IF NOT EXISTS video_url TEXT;
