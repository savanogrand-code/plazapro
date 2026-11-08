-- ==============================================================================
-- FIX F18 — Fix transactions RLS (immutable ledger)
-- Migration: 20260008_fix_transactions_rls.sql
--
-- Drops all existing transaction policies (including the overly-broad
-- "Admins manage transactions" which allowed DELETE/UPDATE) and replaces
-- them with:
--   • Admins can SELECT all transactions
--   • Users can SELECT their own transactions
--   • service_role can INSERT (no UPDATE or DELETE = immutable ledger)
--
-- Existing policies found across schema files:
--   "Admins can view all transactions"       — plaza_transactions_and_ambassadors.sql
--   "Users can view own transactions"        — plaza_transactions_and_ambassadors.sql
--   "Users and system can insert transactions" — plaza_database_audit_and_fixes.sql
-- ==============================================================================

-- Drop all existing transaction-related policies
DROP POLICY IF EXISTS "Admins manage transactions"              ON public.transactions;
DROP POLICY IF EXISTS "Admins read transactions"                ON public.transactions;
DROP POLICY IF EXISTS "Admins can view all transactions"        ON public.transactions;
DROP POLICY IF EXISTS "Users read own transactions"             ON public.transactions;
DROP POLICY IF EXISTS "Users can view own transactions"         ON public.transactions;
DROP POLICY IF EXISTS "Service role inserts transactions"       ON public.transactions;
DROP POLICY IF EXISTS "Users and system can insert transactions" ON public.transactions;

-- Re-create as an immutable ledger: SELECT for admins/users, INSERT for service_role only
CREATE POLICY "Admins read transactions"
  ON public.transactions FOR SELECT
  USING (public.is_admin());

CREATE POLICY "Users read own transactions"
  ON public.transactions FOR SELECT
  USING (auth.uid() = user_id);

CREATE POLICY "Service role inserts transactions"
  ON public.transactions FOR INSERT
  TO service_role
  WITH CHECK (true);

-- Intentionally NO UPDATE or DELETE policies → immutable ledger
