-- Reviews only from people who really traded (safe to run more than once). Run as supabase_admin.
--   1. A review needs a completed deal between those two people, and each person gets one per deal.
--      Before, any signed-in user could review anyone.
--   2. A deal ("offers" row) can only become completed when the buyer AND the seller each confirm it themselves.
--      Before, a buyer could create a deal already marked completed, with anyone, so rule 1 alone would prove nothing.
-- Existing reviews and offers are not changed. Every step the Android app takes still works.

create or replace function public.guard_offer()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  buyer boolean; seller boolean;
begin
  if me is null or public.is_admin() then return new; end if; -- the server and admins

  if tg_op = 'INSERT' then
    if new.status <> 'pending' or new.seller_confirmed_at is not null or new.buyer_confirmed_at is not null or new.counter_amount is not null then
      raise exception 'A new offer must start as pending.' using errcode = '42501';
    end if;
    -- "NaN" counts as larger than every number, so the upper limit refuses it too
    -- An empty amount is refused here, because a later trigger would fill it from offer_amount unchecked
    if new.amount is null or not (new.amount > 0 and new.amount <= 1000000000)
       or new.offer_amount <> new.amount then
      raise exception 'Enter a valid amount.' using errcode = '42501';
    end if;
    if new.buyer_id = new.seller_id
       or not exists (select 1 from public.conversations c where c.id = new.conversation_id
                       and new.buyer_id in (c.participant_1, c.participant_2) and new.seller_id in (c.participant_1, c.participant_2))
       or not (case new.listing_type
                 when 'housing' then exists (select 1 from public.listings l where l.id = new.listing_id and l.owner_id = new.seller_id)
                 when 'marketplace' then exists (select 1 from public.marketplace_listings m where m.id = new.listing_id and m.seller_id = new.seller_id)
                 else false end) then
      raise exception 'You can only make an offer to the seller, in your chat with them.' using errcode = '42501';
    end if;
    return new;
  end if;

  buyer := me = old.buyer_id; seller := me = old.seller_id;
  if (new.id, new.conversation_id, new.listing_id, new.listing_type, new.buyer_id, new.seller_id, new.amount, new.offer_amount, new.created_at)
     is distinct from
     (old.id, old.conversation_id, old.listing_id, old.listing_type, old.buyer_id, old.seller_id, old.amount, old.offer_amount, old.created_at) then
    raise exception 'The people, listing and price of an offer can''t be changed.' using errcode = '42501';
  end if;
  if new.counter_amount is distinct from old.counter_amount
     and not (seller and new.status = 'countered' and new.counter_amount > 0 and new.counter_amount <= 1000000000) then
    raise exception 'Only the seller can suggest another price.' using errcode = '42501';
  end if;

  -- Each side confirms for themselves, once, after the offer was accepted. The server sets the time.
  if new.seller_confirmed_at is distinct from old.seller_confirmed_at then
    if not seller or old.seller_confirmed_at is not null or old.status not in ('accepted', 'buyer_confirmed') then
      raise exception 'Only the seller can confirm the sale, after accepting the offer.' using errcode = '42501';
    end if;
    new.seller_confirmed_at := now();
  end if;
  if new.buyer_confirmed_at is distinct from old.buyer_confirmed_at then
    if not buyer or old.buyer_confirmed_at is not null or old.status not in ('accepted', 'seller_confirmed') then
      raise exception 'Only the buyer can confirm they received it, after the offer is accepted.' using errcode = '42501';
    end if;
    new.buyer_confirmed_at := now();
  end if;

  if new.seller_confirmed_at is distinct from old.seller_confirmed_at or new.buyer_confirmed_at is distinct from old.buyer_confirmed_at then
    -- Worked out here, so two people confirming at the same moment still complete the deal
    new.status := case when new.seller_confirmed_at is null then 'buyer_confirmed'
                       when new.buyer_confirmed_at is null then 'seller_confirmed' else 'completed' end;
  elsif new.status is distinct from old.status and not (case new.status
      when 'accepted'  then (seller and old.status = 'pending') or (buyer and old.status = 'countered')
      when 'declined'  then (seller and old.status = 'pending') or (buyer and old.status = 'countered')
      when 'countered' then seller and old.status = 'pending'
      when 'cancelled' then old.status in ('pending', 'countered', 'accepted')
      else false end) then
    raise exception 'This offer can''t be changed that way.' using errcode = '42501';
  end if;
  return new;
end $$;
revoke all on function public.guard_offer() from public, anon, authenticated;

drop trigger if exists guard_offer on public.offers;
create trigger guard_offer before insert or update on public.offers for each row execute function public.guard_offer();

-- Policies add up, so all three open ones have to go
drop policy if exists "Authenticated users can create reviews" on public.reviews;
drop policy if exists "Students insert reviews" on public.reviews;
drop policy if exists "Users can insert their own reviews." on public.reviews;

drop policy if exists "Reviews need a completed deal" on public.reviews;
create policy "Reviews need a completed deal" on public.reviews for insert to authenticated
  with check (
    reviewer_id = auth.uid()
    and target_user_id = reviewee_id -- a trigger fills in whichever is empty; ratings are counted from either
    and exists (
      select 1 from public.offers o
       where o.id = reviews.deal_id and o.status = 'completed'
         and o.seller_confirmed_at is not null and o.buyer_confirmed_at is not null
         and ((o.buyer_id = reviews.reviewer_id and o.seller_id = reviews.reviewee_id)
           or (o.seller_id = reviews.reviewer_id and o.buyer_id = reviews.reviewee_id))
         and o.listing_id = coalesce(reviews.listing_id, o.listing_id)
         and o.listing_type = reviews.listing_type));

create unique index if not exists reviews_one_per_person_per_deal on public.reviews (deal_id, reviewer_id) where deal_id is not null;

-- Stop, and undo everything above, if another way to add or change reviews is left
do $$
declare v text;
begin
  select string_agg(policyname, ', ') into v from pg_policies
   where schemaname = 'public' and tablename = 'reviews' and cmd in ('INSERT', 'UPDATE', 'ALL')
     and policyname not in ('Reviews need a completed deal', 'Admins can manage all reviews.');
  if v is not null then raise exception 'Unexpected review policies, nothing was changed: %', v; end if;
end $$;
