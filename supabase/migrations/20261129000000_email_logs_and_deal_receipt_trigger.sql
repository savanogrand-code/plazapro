-- ==============================================================================
-- PLAZA SUPER-APP — EMAIL LOGS & DEAL RECEIPT TRIGGER
-- Migration: 20261129000000_email_logs_and_deal_receipt_trigger.sql
-- 1. Creates public.email_logs for Resend delivery auditing.
-- 2. Dispatches deal_receipt emails to both buyer & seller when an offer completes.
-- ==============================================================================

CREATE TABLE IF NOT EXISTS public.email_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  recipient TEXT NOT NULL,
  sender TEXT NOT NULL,
  template_id TEXT,
  subject TEXT,
  resend_id TEXT,
  status TEXT NOT NULL DEFAULT 'sent',
  error_message TEXT,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_email_logs_created_at ON public.email_logs (created_at DESC);
CREATE INDEX IF NOT EXISTS idx_email_logs_recipient ON public.email_logs (recipient);

ALTER TABLE public.email_logs ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Admins can view email logs" ON public.email_logs;
CREATE POLICY "Admins can view email logs"
  ON public.email_logs
  FOR SELECT
  TO authenticated
  USING (public.is_admin());

-- Dispatch deal_receipt emails to both buyer & seller on offer completion
CREATE OR REPLACE FUNCTION public.notify_offer_completed_receipt()
RETURNS TRIGGER AS $func$
DECLARE
  v_service_key TEXT;
  v_buyer_email TEXT;
  v_buyer_name TEXT;
  v_seller_email TEXT;
  v_seller_name TEXT;
  v_item_title TEXT;
  v_amount TEXT;
BEGIN
  IF NEW.status <> 'completed' OR (OLD.status IS NOT DISTINCT FROM 'completed') THEN
    RETURN NEW;
  END IF;

  SELECT value INTO v_service_key
  FROM public.platform_secrets
  WHERE key = 'service_role_key'
  LIMIT 1;

  IF v_service_key IS NULL OR length(v_service_key) <= 20 THEN
    RETURN NEW;
  END IF;

  SELECT email, COALESCE(full_name, 'Campus Buyer')
  INTO v_buyer_email, v_buyer_name
  FROM public.profiles
  WHERE id = NEW.buyer_id;

  SELECT email, COALESCE(full_name, 'Campus Seller')
  INTO v_seller_email, v_seller_name
  FROM public.profiles
  WHERE id = NEW.seller_id;

  IF NEW.listing_type = 'housing' THEN
    SELECT COALESCE(title, 'Campus Hostel Lodge') INTO v_item_title
    FROM public.listings WHERE id = NEW.listing_id;
  ELSE
    SELECT COALESCE(title, 'Marketplace Item') INTO v_item_title
    FROM public.marketplace_listings WHERE id = NEW.listing_id;
  END IF;

  v_item_title := COALESCE(v_item_title, CASE WHEN NEW.listing_type = 'housing' THEN 'Campus Hostel Lodge' ELSE 'Marketplace Item' END);
  v_amount := COALESCE(NEW.offer_amount, NEW.amount, 0)::BIGINT::TEXT;

  IF v_buyer_email IS NOT NULL AND v_buyer_email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$' THEN
    PERFORM net.http_post(
      url := 'https://api.plazapro.shop/functions/v1/send-email',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'Authorization', 'Bearer ' || v_service_key
      ),
      body := jsonb_build_object(
        'template_id', 'deal_receipt',
        'to', v_buyer_email,
        'vars', jsonb_build_object(
          'name', v_buyer_name,
          'item_title', v_item_title,
          'amount', v_amount,
          'other_party_name', v_seller_name,
          'is_buyer', 'true',
          'deal_id', NEW.id::TEXT
        )
      )
    );
  END IF;

  IF v_seller_email IS NOT NULL AND v_seller_email ~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$' THEN
    PERFORM net.http_post(
      url := 'https://api.plazapro.shop/functions/v1/send-email',
      headers := jsonb_build_object(
        'Content-Type', 'application/json',
        'Authorization', 'Bearer ' || v_service_key
      ),
      body := jsonb_build_object(
        'template_id', 'deal_receipt',
        'to', v_seller_email,
        'vars', jsonb_build_object(
          'name', v_seller_name,
          'item_title', v_item_title,
          'amount', v_amount,
          'other_party_name', v_buyer_name,
          'is_buyer', 'false',
          'deal_id', NEW.id::TEXT
        )
      )
    );
  END IF;

  RETURN NEW;
EXCEPTION
  WHEN OTHERS THEN
    RETURN NEW;
END;
$func$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

DROP TRIGGER IF EXISTS trg_offer_completed_receipt ON public.offers;
CREATE TRIGGER trg_offer_completed_receipt
  AFTER UPDATE ON public.offers
  FOR EACH ROW
  EXECUTE FUNCTION public.notify_offer_completed_receipt();
