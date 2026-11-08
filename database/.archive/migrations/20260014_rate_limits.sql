-- ==============================================================================
-- FIX F17 — Rate Limiting Table for SMS OTP and Edge Functions
-- Migration: 20260014_rate_limits.sql
--
-- Provides storage for token-bucket / sliding-window rate limiting in Edge Functions.
-- Row Level Security blocks all public access; service_role has exclusive access.
-- ==============================================================================

CREATE TABLE IF NOT EXISTS public.rate_limits (
  key TEXT PRIMARY KEY,
  count INT NOT NULL DEFAULT 1,
  window_start BIGINT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW()
);

-- Enable RLS — by default, all client roles (anon, authenticated) have NO policies
ALTER TABLE public.rate_limits ENABLE ROW LEVEL SECURITY;

-- Allow only service_role full management
DROP POLICY IF EXISTS "Service role manages rate limits" ON public.rate_limits;
CREATE POLICY "Service role manages rate limits"
  ON public.rate_limits
  FOR ALL
  TO service_role
  USING (true)
  WITH CHECK (true);

-- Index on window_start for scheduled cleanup of stale rate limit rows
CREATE INDEX IF NOT EXISTS idx_rate_limits_window_start ON public.rate_limits (window_start);
