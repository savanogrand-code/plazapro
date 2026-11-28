-- ==============================================================================
-- PLAZA SUPER-APP — USER LISTING STATS RPC
-- Migration: 20261128000000_user_listing_stats_rpc.sql
-- Aggregates housing + marketplace listing counts and revenue server-side.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.get_user_listing_stats(p_user_id UUID)
RETURNS JSONB
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  WITH housing AS (
    SELECT
      COUNT(*)::INT AS total_count,
      COUNT(*) FILTER (WHERE status = 'rented')::INT AS sold_count,
      COALESCE(SUM(rent_amount) FILTER (WHERE status = 'rented'), 0)::BIGINT AS revenue
    FROM public.listings
    WHERE owner_id = p_user_id
  ),
  marketplace AS (
    SELECT
      COUNT(*)::INT AS total_count,
      COUNT(*) FILTER (WHERE status = 'sold')::INT AS sold_count,
      COALESCE(SUM(price) FILTER (WHERE status = 'sold'), 0)::BIGINT AS revenue
    FROM public.marketplace_listings
    WHERE seller_id = p_user_id
  )
  SELECT jsonb_build_object(
    'total_listings', h.total_count + m.total_count,
    'sold_listings', h.sold_count + m.sold_count,
    'active_listings', (h.total_count + m.total_count) - (h.sold_count + m.sold_count),
    'total_revenue', h.revenue + m.revenue
  )
  FROM housing h, marketplace m;
$$;

GRANT EXECUTE ON FUNCTION public.get_user_listing_stats(UUID) TO authenticated;
