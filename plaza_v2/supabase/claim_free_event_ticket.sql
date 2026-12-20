-- Plaza v2: free-event RSVP.
-- Since 20261115000000_security_flaws_and_hardening_patch.sql the app can no
-- longer insert into event_tickets directly, and the only remaining issuer is
-- the paystack-checkout webhook. That leaves free events with no way to issue
-- a ticket. This SECURITY DEFINER function issues one ticket per user for free
-- events only, respecting capacity, and returns the ticket row.
-- Apply on the self-hosted DB (psql or Studio). It is idempotent.

CREATE OR REPLACE FUNCTION public.claim_free_event_ticket(p_event_id uuid, p_user_name text DEFAULT NULL)
RETURNS public.event_tickets
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_event public.campus_events%ROWTYPE;
  v_ticket public.event_tickets%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'Sign in to RSVP.';
  END IF;

  SELECT * INTO v_event FROM public.campus_events WHERE id = p_event_id FOR UPDATE;
  IF NOT FOUND OR v_event.status <> 'active' THEN
    RAISE EXCEPTION 'This event is not available.';
  END IF;
  IF NOT COALESCE(v_event.is_free, false) THEN
    RAISE EXCEPTION 'This is a paid event. Buy a ticket instead.';
  END IF;

  -- One free ticket per person: return the existing one.
  SELECT * INTO v_ticket FROM public.event_tickets
   WHERE event_id = p_event_id AND user_id = v_uid AND status <> 'cancelled'
   LIMIT 1;
  IF FOUND THEN
    RETURN v_ticket;
  END IF;

  IF COALESCE(v_event.capacity, 0) > 0 AND COALESCE(v_event.attendees_count, 0) >= v_event.capacity THEN
    RAISE EXCEPTION 'This event is full.';
  END IF;

  INSERT INTO public.event_tickets (
    event_id, event_title, venue, event_date, time_string, banner_url,
    user_id, user_name, ticket_type, price_paid, ticket_code, status, purchased_at
  ) VALUES (
    v_event.id, v_event.title, v_event.venue, v_event.event_date, v_event.time_string, v_event.banner_url,
    v_uid, COALESCE(NULLIF(trim(p_user_name), ''), 'Student'), 'regular', 0,
    'PLZ-EVT-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 8)),
    'valid', now()
  ) RETURNING * INTO v_ticket;

  UPDATE public.campus_events
     SET attendees_count = COALESCE(attendees_count, 0) + 1
   WHERE id = v_event.id;

  RETURN v_ticket;
END;
$$;

REVOKE ALL ON FUNCTION public.claim_free_event_ticket(uuid, text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.claim_free_event_ticket(uuid, text) TO authenticated;
