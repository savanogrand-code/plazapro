-- ==============================================================================
-- PLAZA CAMPUS EVENTS & ROOMMATE MATCHING MASTER MIGRATION
-- Migration: 20261112000000_events_and_roommates_engine.sql
-- ==============================================================================

-- 1. Enhance event_tickets with security, transfer, claim & gatekeeper audit columns
ALTER TABLE public.event_tickets 
  ADD COLUMN IF NOT EXISTS claimed_by_user_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS claimed_at timestamp with time zone,
  ADD COLUMN IF NOT EXISTS transferred_from_user_id uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS claim_token text UNIQUE,
  ADD COLUMN IF NOT EXISTS security_hash text,
  ADD COLUMN IF NOT EXISTS check_in_at timestamp with time zone,
  ADD COLUMN IF NOT EXISTS check_in_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  ADD COLUMN IF NOT EXISTS check_in_gate text DEFAULT 'Main Gate';

CREATE INDEX IF NOT EXISTS idx_event_tickets_code ON public.event_tickets (ticket_code);
CREATE INDEX IF NOT EXISTS idx_event_tickets_claim_token ON public.event_tickets (claim_token);
CREATE INDEX IF NOT EXISTS idx_event_tickets_event_status ON public.event_tickets (event_id, status);

-- 2. Create Gatekeeper PINs table for door volunteer check-in authorization
CREATE TABLE IF NOT EXISTS public.event_gatekeeper_pins (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  event_id uuid NOT NULL REFERENCES public.campus_events(id) ON DELETE CASCADE,
  pin_code text NOT NULL,
  gate_label text NOT NULL DEFAULT 'Main Gate',
  created_by uuid REFERENCES public.profiles(id) ON DELETE SET NULL,
  is_active boolean NOT NULL DEFAULT true,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  expires_at timestamp with time zone
);

CREATE INDEX IF NOT EXISTS idx_event_gatekeeper_pins_lookup 
  ON public.event_gatekeeper_pins (event_id, pin_code, is_active);

-- Enable RLS on event_gatekeeper_pins
ALTER TABLE public.event_gatekeeper_pins ENABLE ROW LEVEL SECURITY;

-- Organizers can manage pins for their own events
CREATE POLICY "Organizers manage gatekeeper pins" 
  ON public.event_gatekeeper_pins
  FOR ALL
  TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.campus_events e
      WHERE e.id = event_gatekeeper_pins.event_id 
        AND (e.organizer_id = auth.uid() OR EXISTS (
          SELECT 1 FROM public.profiles p WHERE p.id = auth.uid() AND p.is_admin = true
        ))
    )
  );

-- Anyone authenticated can verify pins via RPC, but read policy allows active pin checks
CREATE POLICY "Volunteers verify active pins"
  ON public.event_gatekeeper_pins
  FOR SELECT
  TO authenticated
  USING (is_active = true);

-- 3. Atomic Ticket Check-In RPC Function
CREATE OR REPLACE FUNCTION public.check_in_event_ticket(
  p_ticket_code text,
  p_event_id uuid,
  p_gate_label text DEFAULT 'Main Gate',
  p_scanner_id uuid DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_ticket record;
  v_event record;
BEGIN
  -- Clean input
  p_ticket_code := trim(upper(p_ticket_code));

  -- Lookup ticket
  SELECT * INTO v_ticket 
  FROM public.event_tickets 
  WHERE upper(ticket_code) = p_ticket_code
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object(
      'success', false,
      'status', 'invalid',
      'message', 'Ticket not found. Invalid code or pass.'
    );
  END IF;

  -- Verify event match
  IF v_ticket.event_id <> p_event_id THEN
    RETURN jsonb_build_object(
      'success', false,
      'status', 'wrong_event',
      'message', 'Ticket is for a different campus event.'
    );
  END IF;

  -- Check if already used
  IF v_ticket.status = 'used' THEN
    RETURN jsonb_build_object(
      'success', false,
      'status', 'already_used',
      'message', 'Ticket was ALREADY CHECKED IN at ' || 
                 coalesce(to_char(v_ticket.check_in_at, 'HH12:MI AM'), 'earlier') || 
                 ' (' || coalesce(v_ticket.check_in_gate, 'Main Gate') || ')',
      'check_in_at', v_ticket.check_in_at,
      'check_in_gate', v_ticket.check_in_gate,
      'attendee_name', v_ticket.user_name,
      'ticket_type', v_ticket.ticket_type
    );
  END IF;

  -- Mark ticket as used and record gate audit
  UPDATE public.event_tickets
  SET 
    status = 'used',
    check_in_at = now(),
    check_in_by = coalesce(p_scanner_id, auth.uid()),
    check_in_gate = coalesce(p_gate_label, 'Main Gate')
  WHERE id = v_ticket.id;

  -- Increment event attendees count
  UPDATE public.campus_events
  SET attendees_count = coalesce(attendees_count, 0) + 1
  WHERE id = p_event_id;

  RETURN jsonb_build_object(
    'success', true,
    'status', 'admitted',
    'message', 'Ticket verified! Welcome ' || v_ticket.user_name,
    'attendee_name', v_ticket.user_name,
    'ticket_type', v_ticket.ticket_type,
    'ticket_code', v_ticket.ticket_code,
    'check_in_at', now()
  );
END;
$$;

-- 4. Gatekeeper PIN Verification RPC Function
CREATE OR REPLACE FUNCTION public.verify_gatekeeper_pin(
  p_event_id uuid,
  p_pin text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_pin record;
  v_event record;
BEGIN
  p_pin := trim(p_pin);

  SELECT * INTO v_pin
  FROM public.event_gatekeeper_pins
  WHERE event_id = p_event_id 
    AND pin_code = p_pin
    AND is_active = true
    AND (expires_at IS NULL OR expires_at > now())
  LIMIT 1;

  IF NOT FOUND THEN
    RETURN jsonb_build_object(
      'valid', false,
      'message', 'Invalid or expired 6-digit Gatekeeper PIN.'
    );
  END IF;

  SELECT id, title, venue, event_date INTO v_event
  FROM public.campus_events
  WHERE id = p_event_id;

  RETURN jsonb_build_object(
    'valid', true,
    'gate_label', v_pin.gate_label,
    'event_title', v_event.title,
    'venue', v_event.venue,
    'event_id', p_event_id
  );
END;
$$;

-- 5. Ticket Claim & Transfer RPC Function
CREATE OR REPLACE FUNCTION public.claim_event_ticket(
  p_claim_token text,
  p_recipient_user_id uuid,
  p_recipient_user_name text
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_ticket record;
BEGIN
  p_claim_token := trim(p_claim_token);

  SELECT * INTO v_ticket 
  FROM public.event_tickets 
  WHERE claim_token = p_claim_token
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object(
      'success', false,
      'message', 'Invalid or expired ticket claim link.'
    );
  END IF;

  IF v_ticket.claimed_by_user_id IS NOT NULL THEN
    RETURN jsonb_build_object(
      'success', false,
      'message', 'This ticket pass has already been claimed by another student.'
    );
  END IF;

  -- Transfer ownership
  UPDATE public.event_tickets
  SET 
    transferred_from_user_id = user_id,
    claimed_by_user_id = p_recipient_user_id,
    user_id = p_recipient_user_id,
    user_name = p_recipient_user_name,
    claimed_at = now()
  WHERE id = v_ticket.id;

  RETURN jsonb_build_object(
    'success', true,
    'message', 'Ticket successfully transferred to your digital wallet!',
    'ticket_code', v_ticket.ticket_code,
    'event_title', v_ticket.event_title
  );
END;
$$;

-- 6. Create Roommate Handshakes Table
CREATE TABLE IF NOT EXISTS public.roommate_handshakes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id uuid NOT NULL REFERENCES public.roommate_requests(id) ON DELETE CASCADE,
  sender_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  receiver_id uuid NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'declined', 'cancelled')),
  intro_note text,
  compatibility_score integer DEFAULT 50,
  shared_highlights text[] DEFAULT '{}',
  chat_thread_id text,
  created_at timestamp with time zone NOT NULL DEFAULT now(),
  accepted_at timestamp with time zone,
  updated_at timestamp with time zone NOT NULL DEFAULT now(),
  CONSTRAINT unique_handshake_per_request UNIQUE (request_id, sender_id)
);

CREATE INDEX IF NOT EXISTS idx_roommate_handshakes_receiver 
  ON public.roommate_handshakes (receiver_id, status);
CREATE INDEX IF NOT EXISTS idx_roommate_handshakes_sender 
  ON public.roommate_handshakes (sender_id, status);

-- Enable RLS on roommate_handshakes
ALTER TABLE public.roommate_handshakes ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view handshakes they are involved in"
  ON public.roommate_handshakes
  FOR SELECT
  TO authenticated
  USING (auth.uid() = sender_id OR auth.uid() = receiver_id);

CREATE POLICY "Users can create handshakes"
  ON public.roommate_handshakes
  FOR INSERT
  TO authenticated
  WITH CHECK (auth.uid() = sender_id);

CREATE POLICY "Receivers can update handshake status"
  ON public.roommate_handshakes
  FOR UPDATE
  TO authenticated
  USING (auth.uid() = receiver_id OR auth.uid() = sender_id);

-- 7. Add lifestyle habits column to profiles if not present
ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS lifestyle_habits jsonb DEFAULT '{}'::jsonb;
