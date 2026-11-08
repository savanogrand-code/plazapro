-- ==============================================================================
-- FIX F27 — Add is_active column to campus_announcements
-- Migration: 20260012_fix_announcements.sql
--
-- Adds missing is_active column queried by the mobile feed and creates
-- index for fast retrieval of active announcements.
-- ==============================================================================

ALTER TABLE public.campus_announcements
  ADD COLUMN IF NOT EXISTS is_active BOOLEAN NOT NULL DEFAULT true;

CREATE INDEX IF NOT EXISTS idx_announcements_active_created
  ON public.campus_announcements (is_active, created_at DESC)
  WHERE is_active = true;
