-- ==============================================================================
-- PLAZA SUPER-APP — RESEND EMAIL & PIONEER PASS PIPELINE
-- Migration: 20261110000000_resend_email_integration.sql
-- Enables zero-trust transactional email delivery via Resend & Supabase Edge Functions.
-- Status: EXECUTED & VERIFIED ON SUPABASE POSTGRESQL PRODUCTION
-- ==============================================================================

-- 1. Enable asynchronous networking extension (pg_net)
CREATE EXTENSION IF NOT EXISTS pg_net;

-- 2. Ensure campus_waitlist has required notification columns & indexes
ALTER TABLE public.campus_waitlist
  ADD COLUMN IF NOT EXISTS email TEXT,
  ADD COLUMN IF NOT EXISTS metadata JSONB DEFAULT '{}'::jsonb NOT NULL,
  ADD COLUMN IF NOT EXISTS is_notified BOOLEAN DEFAULT false NOT NULL,
  ADD COLUMN IF NOT EXISTS notified_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_campus_waitlist_email
  ON public.campus_waitlist (email)
  WHERE email IS NOT NULL;

-- 3. Dedicated zero-trust vault for internal Edge Function dispatch
CREATE TABLE IF NOT EXISTS public.platform_secrets (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  updated_at TIMESTAMPTZ DEFAULT now() NOT NULL
);

ALTER TABLE public.platform_secrets ENABLE ROW LEVEL SECURITY;
-- Note: No RLS policies created for anon or authenticated roles.
-- Only postgres superuser and SECURITY DEFINER functions can access platform_secrets.

-- 4. Trigger function to automatically dispatch Pioneer Pass welcome email
CREATE OR REPLACE FUNCTION public.notify_waitlist_pioneer_email()
RETURNS TRIGGER AS $func$
DECLARE
  v_email TEXT;
  v_service_key TEXT;
BEGIN
  -- Extract email from column or metadata
  v_email := COALESCE(NEW.email, NEW.metadata->>'email');
  
  -- Only dispatch if email was provided and matches valid pattern
  IF v_email IS NOT NULL AND v_email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$' THEN
    -- Look up service role key from platform_secrets
    SELECT value INTO v_service_key
    FROM public.platform_secrets
    WHERE key = 'service_role_key'
    LIMIT 1;

    -- Safely attempt non-blocking HTTP call via pg_net
    IF v_service_key IS NOT NULL AND length(v_service_key) > 20 THEN
      PERFORM net.http_post(
        url := 'https://uroekdmwwuqfllalhbma.supabase.co/functions/v1/send-email',
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'Authorization', 'Bearer ' || v_service_key
        ),
        body := jsonb_build_object(
          'template_id', 'welcome_pioneer',
          'to', v_email,
          'vars', jsonb_build_object(
            'name', NEW.full_name,
            'ticket_number', coalesce(NEW.ticket_number, 'VIP-FULAFIA-#0500'),
            'campus_role', coalesce(NEW.campus_role, 'Student'),
            'department', coalesce(NEW.department, 'General Studies')
          )
        )
      );
    END IF;
  END IF;
  RETURN NEW;
EXCEPTION
  WHEN OTHERS THEN
    -- Never abort waitlist insertion if email dispatch encounters network issues
    RETURN NEW;
END;
$func$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

-- 5. Attach trigger to campus_waitlist
DROP TRIGGER IF EXISTS trg_waitlist_pioneer_email ON public.campus_waitlist;
CREATE TRIGGER trg_waitlist_pioneer_email
  AFTER INSERT ON public.campus_waitlist
  FOR EACH ROW EXECUTE FUNCTION public.notify_waitlist_pioneer_email();
