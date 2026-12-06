-- Lightweight, privacy-safe conversion funnel tracking for Landing + Flutter App
CREATE TABLE IF NOT EXISTS public.funnel_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id TEXT NOT NULL,
  user_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  event_name TEXT NOT NULL,
  source TEXT NOT NULL DEFAULT 'app', -- 'landing' | 'app'
  listing_id TEXT,
  listing_type TEXT, -- 'marketplace' | 'housing' | 'academics' | 'food' | 'events'
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_funnel_events_name_created
  ON public.funnel_events (event_name, created_at DESC);

CREATE INDEX IF NOT EXISTS idx_funnel_events_session
  ON public.funnel_events (session_id, created_at ASC);

ALTER TABLE public.funnel_events ENABLE ROW LEVEL SECURITY;

-- Allow both guests (anon) and signed-in users (authenticated) to log funnel events
DROP POLICY IF EXISTS "Allow anon and auth insert funnel events" ON public.funnel_events;
CREATE POLICY "Allow anon and auth insert funnel events"
  ON public.funnel_events
  FOR INSERT
  TO anon, authenticated
  WITH CHECK (
    user_id IS NULL OR user_id = auth.uid()
  );

-- Only admins can read funnel analytics
DROP POLICY IF EXISTS "Admins can read funnel events" ON public.funnel_events;
CREATE POLICY "Admins can read funnel events"
  ON public.funnel_events
  FOR SELECT
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.profiles p
      WHERE p.id = auth.uid() AND p.is_admin = true
    )
  );

-- Server-side 30-day funnel conversion summary RPC (Admin only)
CREATE OR REPLACE FUNCTION public.get_funnel_conversion_stats(days_back INT DEFAULT 30)
RETURNS JSONB
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  is_adm BOOLEAN;
  since_ts TIMESTAMPTZ := now() - make_interval(days => days_back);
  v_landing_views INT;
  v_landing_clicks INT;
  v_guest_entries INT;
  v_item_views INT;
  v_auth_prompts INT;
  v_auth_completed INT;
  v_offers_chats INT;
BEGIN
  SELECT COALESCE(is_admin, false) INTO is_adm
  FROM public.profiles
  WHERE id = auth.uid();

  IF NOT COALESCE(is_adm, false) THEN
    RAISE EXCEPTION 'Forbidden: admin access required';
  END IF;

  SELECT COUNT(DISTINCT session_id) INTO v_landing_views
  FROM public.funnel_events
  WHERE created_at >= since_ts AND event_name = 'landing_view';

  SELECT COUNT(DISTINCT session_id) INTO v_landing_clicks
  FROM public.funnel_events
  WHERE created_at >= since_ts AND event_name IN ('landing_item_click', 'landing_hero_cta_click', 'landing_search');

  SELECT COUNT(DISTINCT session_id) INTO v_guest_entries
  FROM public.funnel_events
  WHERE created_at >= since_ts AND event_name = 'app_guest_entry';

  SELECT COUNT(DISTINCT session_id) INTO v_item_views
  FROM public.funnel_events
  WHERE created_at >= since_ts AND event_name = 'item_view';

  SELECT COUNT(DISTINCT session_id) INTO v_auth_prompts
  FROM public.funnel_events
  WHERE created_at >= since_ts AND event_name = 'auth_prompt_shown';

  SELECT COUNT(DISTINCT session_id) INTO v_auth_completed
  FROM public.funnel_events
  WHERE created_at >= since_ts AND event_name = 'auth_completed';

  SELECT COUNT(DISTINCT session_id) INTO v_offers_chats
  FROM public.funnel_events
  WHERE created_at >= since_ts AND event_name IN ('offer_sent', 'chat_started', 'inspection_requested');

  RETURN jsonb_build_object(
    'landing_views', COALESCE(v_landing_views, 0),
    'landing_clicks', COALESCE(v_landing_clicks, 0),
    'guest_entries', COALESCE(v_guest_entries, 0),
    'item_views', COALESCE(v_item_views, 0),
    'auth_prompts', COALESCE(v_auth_prompts, 0),
    'auth_completed', COALESCE(v_auth_completed, 0),
    'offers_and_chats', COALESCE(v_offers_chats, 0)
  );
END;
$$;
