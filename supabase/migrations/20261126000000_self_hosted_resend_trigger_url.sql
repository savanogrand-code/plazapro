-- ==============================================================================
-- PLAZA SUPER-APP — SELF-HOSTED RESEND EMAIL TRIGGER CUTOVER
-- Migration: 20261126000000_self_hosted_resend_trigger_url.sql
-- Updates notify_waitlist_pioneer_email() to dispatch via self-hosted Supabase
-- (https://api.plazapro.shop/functions/v1/send-email).
-- ==============================================================================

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
        url := 'https://api.plazapro.shop/functions/v1/send-email',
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
