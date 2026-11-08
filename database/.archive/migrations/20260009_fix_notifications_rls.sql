-- ==============================================================================
-- FIX F19 — Fix notifications RLS
-- Migration: 20260009_fix_notifications_rls.sql
--
-- Removes the user-writable INSERT policy on notifications (which allowed any
-- authenticated user to inject arbitrary notifications for any user_id) and
-- replaces it with a service_role-only INSERT policy.
--
-- Existing policies found:
--   "Users can view own notifications"        — plaza_master_unified_schema.sql
--   "Users and system can insert notifications" — plaza_master_unified_schema.sql
--   "Users can update own notifications"      — plaza_master_unified_schema.sql
--   "Users can delete own notifications"      — plaza_master_unified_schema.sql
-- ==============================================================================

-- Drop the insecure user-writable insert policy (and any variant names)
DROP POLICY IF EXISTS "Users insert notifications"              ON public.notifications;
DROP POLICY IF EXISTS "Anyone insert notifications"             ON public.notifications;
DROP POLICY IF EXISTS "Users and system can insert notifications" ON public.notifications;

-- Drop existing read/update policies so we can re-create them cleanly
DROP POLICY IF EXISTS "Users can view own notifications"   ON public.notifications;
DROP POLICY IF EXISTS "Users read own notifications"       ON public.notifications;
DROP POLICY IF EXISTS "Users can update own notifications" ON public.notifications;
DROP POLICY IF EXISTS "Users update own notifications"     ON public.notifications;

-- service_role-only INSERT (backend/edge-functions insert notifications)
CREATE POLICY "Service role inserts notifications"
  ON public.notifications FOR INSERT
  TO service_role
  WITH CHECK (true);

-- Users read only their own notifications
CREATE POLICY "Users read own notifications"
  ON public.notifications FOR SELECT
  USING (auth.uid() = user_id);

-- Users can mark their own notifications as read (UPDATE only)
CREATE POLICY "Users update own notifications"
  ON public.notifications FOR UPDATE
  USING (auth.uid() = user_id);
