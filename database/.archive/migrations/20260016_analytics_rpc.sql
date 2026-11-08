-- ==============================================================================
-- FIX F47 — Server-Side Aggregation RPC for Platform Analytics
-- Migration: 20260016_analytics_rpc.sql
--
-- Replaces client-side full-table downloads with fast PostgreSQL COUNT(*) and SUM()
-- aggregations. Avoids the PostgREST 1000-row truncate issue.
-- ==============================================================================

CREATE OR REPLACE FUNCTION public.get_platform_analytics()
RETURNS JSONB
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_total_users INT;
  v_verified_students INT;
  v_total_landlords INT;
  v_active_market_listings INT;
  v_active_housing_listings INT;
  v_total_services INT;
  v_total_events INT;
  v_total_materials INT;
  v_total_traded_volume NUMERIC;
BEGIN
  -- Verify caller is admin or moderator
  IF NOT public.is_moderator() THEN
    RAISE EXCEPTION 'Access denied: Staff privileges required to view platform analytics.';
  END IF;

  -- 1. Profiles metrics
  SELECT
    COUNT(*),
    COUNT(*) FILTER (WHERE is_verified = true),
    COUNT(*) FILTER (WHERE role IN ('vendor', 'landlord', 'both'))
  INTO
    v_total_users,
    v_verified_students,
    v_total_landlords
  FROM public.profiles;

  -- 2. Marketplace listings
  SELECT
    COUNT(*) FILTER (WHERE status = 'active'),
    COALESCE(SUM(price) FILTER (WHERE status = 'active'), 0)
  INTO
    v_active_market_listings,
    v_total_traded_volume
  FROM public.marketplace_listings;

  -- 3. Housing listings
  SELECT
    COUNT(*) FILTER (WHERE status = 'active'),
    v_total_traded_volume + COALESCE(SUM(rent_amount) FILTER (WHERE status = 'active'), 0)
  INTO
    v_active_housing_listings,
    v_total_traded_volume
  FROM public.listings;

  -- 4. Services count
  SELECT COUNT(*) INTO v_total_services FROM public.campus_services;

  -- 5. Events count
  SELECT COUNT(*) INTO v_total_events FROM public.campus_events;

  -- 6. Academic materials count
  SELECT COUNT(*) INTO v_total_materials FROM public.academic_materials;

  RETURN jsonb_build_object(
    'total_users', v_total_users,
    'verified_students', v_verified_students,
    'total_landlords', v_total_landlords,
    'active_market_listings', v_active_market_listings,
    'active_housing_listings', v_active_housing_listings,
    'total_services', v_total_services,
    'total_events', v_total_events,
    'total_materials', v_total_materials,
    'total_traded_volume', v_total_traded_volume
  );
END;
$$;
