-- Plaza: ticket confirmation emails, sent from the database.
-- Fires on every new event_tickets row, so it covers free RSVPs
-- (claim_free_event_ticket) and Paystack-issued paid tickets alike; neither
-- sent an email before. It uses the same pattern as notify_offer_completed_receipt:
-- pg_net -> send-email edge function with the service key from platform_secrets.
-- The email failing never blocks ticket creation. Idempotent; apply on the
-- self-hosted DB after claim_free_event_ticket.sql.

CREATE OR REPLACE FUNCTION public.notify_event_ticket_issued()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_service_key TEXT;
  v_email TEXT;
BEGIN
  SELECT value INTO v_service_key FROM public.platform_secrets WHERE key = 'service_role_key' LIMIT 1;
  IF v_service_key IS NULL OR length(v_service_key) <= 20 THEN
    RETURN NEW;
  END IF;

  SELECT COALESCE(u.email, p.email) INTO v_email
    FROM auth.users u
    LEFT JOIN public.profiles p ON p.id = u.id
   WHERE u.id = NEW.user_id;

  IF v_email IS NULL OR v_email !~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$' THEN
    RETURN NEW;
  END IF;

  PERFORM net.http_post(
    url := 'https://api.plazapro.shop/functions/v1/send-email',
    headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer ' || v_service_key),
    body := jsonb_build_object(
      'template_id', 'event_ticket',
      'to', v_email,
      'vars', jsonb_build_object(
        'name', COALESCE(NEW.user_name, 'there'),
        'event_title', NEW.event_title,
        'ticket_code', NEW.ticket_code,
        'ticket_type', NEW.ticket_type,
        'venue', NEW.venue,
        'event_date', to_char(NEW.event_date AT TIME ZONE 'Africa/Lagos', 'Dy DD Mon YYYY')
                      || COALESCE(' · ' || NEW.time_string, ''),
        'price_paid', COALESCE(NEW.price_paid, 0)::TEXT
      )
    )
  );
  RETURN NEW;
EXCEPTION WHEN OTHERS THEN
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_event_ticket_issued_email ON public.event_tickets;
CREATE TRIGGER trg_event_ticket_issued_email
  AFTER INSERT ON public.event_tickets
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_event_ticket_issued();
