-- ==============================================================================
-- FIX F6 — Drop Client-Side Ticket Minting (Service-Role Only for Inserts)
-- Migration: 20260003_fix_ticket_rls.sql
--
-- Closes vulnerability where users could bypass Paystack and mint their own
-- event tickets directly via PostgREST INSERT.
-- ==============================================================================

-- 1. Ensure RLS is enabled on event_tickets
ALTER TABLE public.event_tickets ENABLE ROW LEVEL SECURITY;

-- 2. Drop all insecure client insert policies
DROP POLICY IF EXISTS "Users can insert their own tickets." ON public.event_tickets;
DROP POLICY IF EXISTS "Users can insert event tickets." ON public.event_tickets;
DROP POLICY IF EXISTS "Users insert own tickets" ON public.event_tickets;
DROP POLICY IF EXISTS "Authenticated users can insert tickets" ON public.event_tickets;

-- 3. Only the backend (service_role via Paystack Edge Function) may insert tickets
DROP POLICY IF EXISTS "Service role inserts tickets" ON public.event_tickets;
CREATE POLICY "Service role inserts tickets"
  ON public.event_tickets
  FOR INSERT
  TO service_role
  WITH CHECK (true);

-- 4. Users can only view tickets that belong to their own user_id
DROP POLICY IF EXISTS "Users view own tickets" ON public.event_tickets;
DROP POLICY IF EXISTS "Users can view their own tickets." ON public.event_tickets;
CREATE POLICY "Users view own tickets"
  ON public.event_tickets
  FOR SELECT
  USING (
    auth.uid() = user_id
    OR public.is_admin()
  );

-- 5. Only admins or service_role can update ticket status (e.g., check-in / invalidate)
DROP POLICY IF EXISTS "Users update own tickets" ON public.event_tickets;
DROP POLICY IF EXISTS "Admins manage tickets" ON public.event_tickets;
CREATE POLICY "Admins manage tickets"
  ON public.event_tickets
  FOR ALL
  USING (public.is_admin());
