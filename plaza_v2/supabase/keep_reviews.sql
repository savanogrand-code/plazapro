-- A review keeps its deal number after the chat is deleted (safe to run more than once). Run as supabase_admin.
-- Deleting a chat deletes its deals, and this link then emptied reviews.deal_id. Ratings count only reviews with a
-- deal, so someone could delete a chat to hide a bad review. New reviews are still checked against a real,
-- completed deal by the rule in reviews_real_deals.sql. No reviews are changed.
alter table public.reviews drop constraint if exists reviews_deal_id_fkey;
do $$
begin
  if exists (select 1 from pg_constraint where conrelid = 'public.reviews'::regclass and confrelid = 'public.offers'::regclass) then
    raise exception 'Another link from reviews to offers is left, nothing was changed';
  end if;
  if not exists (select 1 from pg_policies where tablename = 'reviews' and policyname = 'Reviews need a completed deal') then
    raise exception 'Run reviews_real_deals.sql first, nothing was changed';
  end if;
end $$;
