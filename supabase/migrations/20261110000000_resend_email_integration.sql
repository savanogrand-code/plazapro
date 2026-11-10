-- ==============================================================================
-- PLAZA SUPER-APP — RESEND EMAIL & PIONEER PASS PIPELINE
-- Migration: 20261110000000_resend_email_integration.sql
-- Enables zero-trust transactional email delivery via Resend & Supabase Edge Functions.
-- ==============================================================================

-- 1. Ensure email column exists on campus_waitlist for Pioneer Pass notifications
ALTER TABLE public.campus_waitlist
  ADD COLUMN IF NOT EXISTS email TEXT;

CREATE INDEX IF NOT EXISTS idx_campus_waitlist_email
  ON public.campus_waitlist (email)
  WHERE email IS NOT NULL;

-- 2. Optional: Trigger function to dispatch Pioneer Pass welcome email via pg_net
-- (Safe: only activates if pg_net extension is enabled; otherwise uses Supabase Database Webhooks)
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM pg_extension WHERE extname = 'pg_net') THEN
    CREATE OR REPLACE FUNCTION public.notify_waitlist_pioneer_email()
    RETURNS TRIGGER AS $func$
    DECLARE
      v_email TEXT;
      v_service_key TEXT;
    BEGIN
      -- Extract email from column or metadata
      v_email := COALESCE(NEW.email, NEW.metadata->>'email');
      
      -- Only dispatch if email was provided
      IF v_email IS NOT NULL AND v_email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$' THEN
        -- Safely attempt HTTP call via pg_net
        PERFORM net.http_post(
          url := 'https://uroekdmwwuqfllalhbma.supabase.co/functions/v1/send-email',
          headers := jsonb_build_object(
            'Content-Type', 'application/json',
            'Authorization', 'Bearer ' || coalesce(current_setting('app.settings.service_role_key', true), '')
          ),
          body := jsonb_build_object(
            'template_id', 'welcome_pioneer',
            'to', v_email,
            'vars', jsonb_build_object(
              'name', NEW.full_name,
              'ticket_number', NEW.ticket_number,
              'campus_role', NEW.role,
              'department', NEW.department
            )
          )
        );
      END IF;
      RETURN NEW;
    EXCEPTION
      WHEN OTHERS THEN
        -- Never abort waitlist insertion if email dispatch fails
        RETURN NEW;
    END;
    $func$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

    DROP TRIGGER IF EXISTS trg_waitlist_pioneer_email ON public.campus_waitlist;
    CREATE TRIGGER trg_waitlist_pioneer_email
      AFTER INSERT ON public.campus_waitlist
      FOR EACH ROW EXECUTE FUNCTION public.notify_waitlist_pioneer_email();
  END IF;
END $$;
