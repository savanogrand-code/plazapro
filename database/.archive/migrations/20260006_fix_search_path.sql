-- ==============================================================================
-- FIX F14 — SET search_path on all SECURITY DEFINER functions
-- Migration: 20260006_fix_search_path.sql
--
-- Applies SET search_path = public to every SECURITY DEFINER function found
-- across the schema files so that search_path injection attacks are mitigated.
--
-- Functions found (via grep across all database/*.sql files):
--   public.is_admin()                     — plaza_master_unified_schema.sql, plaza_admin_promote.sql
--   public.handle_new_user()              — plaza_master_unified_schema.sql
--   public.protect_profile_roles()        — plaza_kyc_and_security_hardening.sql, plaza_hardening_and_indexes.sql
--   public.enforce_profile_immutability() — plaza_master_unified_schema.sql, plaza_database_audit_and_fixes.sql
--   public.award_verification_points()    — plaza_master_unified_schema.sql
--   public.on_new_message_update_conversation() — plaza_hardening_and_indexes.sql
--   public.get_admin_dashboard_metrics()  — plaza_hardening_and_indexes.sql
--   public.log_admin_action_trigger()     — plaza_kyc_and_security_hardening.sql
--
-- NOTE: protect_profile_roles() is already corrected by migrations 20260001 and
--       20260002, and is_admin() is redefined in 20260013. The ALTER statements
--       here are belt-and-suspenders guards for any in-database version that
--       hasn't been replaced yet.
-- ==============================================================================

ALTER FUNCTION public.is_admin()
  SET search_path = public;

ALTER FUNCTION public.handle_new_user()
  SET search_path = public;

ALTER FUNCTION public.protect_profile_roles()
  SET search_path = public;

ALTER FUNCTION public.enforce_profile_immutability()
  SET search_path = public;

ALTER FUNCTION public.award_verification_points()
  SET search_path = public;

ALTER FUNCTION public.on_new_message_update_conversation()
  SET search_path = public;

ALTER FUNCTION public.get_admin_dashboard_metrics()
  SET search_path = public;

ALTER FUNCTION public.log_admin_action_trigger()
  SET search_path = public;
