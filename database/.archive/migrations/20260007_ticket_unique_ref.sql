-- ==============================================================================
-- FIX F15 — UNIQUE constraint on event_tickets.payment_reference
-- Migration: 20260007_ticket_unique_ref.sql
--
-- Adds a UNIQUE constraint on event_tickets.payment_reference to prevent
-- duplicate payment references from being inserted (e.g. replay attacks or
-- accidental double-processing).
--
-- Note: PostgreSQL does not support "ADD CONSTRAINT IF NOT EXISTS" before v15.
-- We use a DO block to safely skip if the constraint already exists.
-- ==============================================================================

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.table_constraints
    WHERE table_schema    = 'public'
      AND table_name      = 'event_tickets'
      AND constraint_name = 'event_tickets_payment_reference_key'
      AND constraint_type = 'UNIQUE'
  ) THEN
    ALTER TABLE public.event_tickets
      ADD CONSTRAINT event_tickets_payment_reference_key
      UNIQUE (payment_reference);
  END IF;
END;
$$;
