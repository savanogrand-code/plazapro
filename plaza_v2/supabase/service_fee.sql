-- Jef's price for posting a service: ₦500. It was saved as ₦1,000 at every campus. Services are still "soon", so nobody has paid it.
-- Changes only that price, and only where it is still 1,000. Safe to run twice.
with changed as (
  update public.sections set fee = 500, updated_at = now() where section = 'services' and fee = 1000 returning campus_id)
insert into public.admin_audit_logs (admin_name, action, target, category, campus_id, details)
  select 'Server, for Jef', 'Changed a section', 'Services', 'Content', campus_id, 'fee 1000 → 500' from changed;
