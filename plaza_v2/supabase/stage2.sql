-- Stage 2 (safe to run more than once). Run as supabase_admin, after app_201.sql.
--   1. Search: titles, descriptions and areas, forgiving small spelling mistakes
--   2. Chat: offers that can be accepted, phone numbers shared only by their owner, limits on chat files
--   3. A verified student or resident can apply as a host and keeps the badge meanwhile
--   4. Events close themselves (inside plaza_nightly), and ticket money for them can still be paid out

-- ── 1. Search ───────────────────────────────────────────────────────────────
create extension if not exists fuzzystrmatch with schema extensions;

-- "I need a Fridge" → {fridge}
create or replace function public.search_words(p text) returns text[] language sql immutable set search_path = '' as $$
  select coalesce(array_agg(w order by n), '{}') from (
    select left(w, 40) w, min(n) n from regexp_split_to_table(lower(left(coalesce(p, ''), 200)), '[^[:alnum:]]+') with ordinality x(w, n)
     where w <> '' and w not in ('a', 'an', 'the', 'in', 'at', 'on', 'of', 'to', 'for', 'and', 'or', 'with', 'near', 'my', 'i', 'need', 'want')
     group by left(w, 40) order by 2 limit 8) y $$;

-- The same letters, or one or two different. The first letter has to be right, so "table" doesn't find "cable".
create or replace function public.nearly(a text, b text) returns boolean language sql immutable strict set search_path = '' as $$
  select left(a, 1) = left(b, 1) and length(a) >= 4 and length(b) <= 40 and abs(length(a) - length(b)) <= 2 and a !~ '\d' and (
    (length(a) = length(b) and (select array_agg(c order by c) from regexp_split_to_table(a, '') c) = (select array_agg(c order by c) from regexp_split_to_table(b, '') c) and extensions.levenshtein(a, b) <= 2)
    or extensions.levenshtein(a, b) <= case when length(a) >= 7 then 2 when length(a) >= 5 then 1 else 0 end) $$;

-- Other names for the same thing: "phones" → {phones, phone}, "fridge" → {fridge, refrigerator}
create or replace function public.also_called(w text) returns text[] language sql immutable set search_path = '' as $$
  select array[w] || case when w ~ '^\D{3,}s$' then array[left(w, -1)] else '{}' end || case
    when w in ('fridge', 'fridges') then array['refrigerator'] when w = 'tv' then array['television'] when w = 'television' then array['tv']
    when w in ('shoe', 'shoes') then array['sneaker', 'slides'] when w in ('clothes', 'cloth') then array['fashion'] when w in ('selfcon', 'selfcontain', 'selfcontained') then array['self-con', 'self con']
    else '{}'::text[] end $$;

-- How well a post fits every word: 3 in the title, 2 elsewhere, 1 nearly, 0 not at all
create or replace function public.search_fit(words text[], title text, about text, place text) returns int language plpgsql immutable set search_path = '' as $$
declare w text; names text[]; best int := 3; t text := lower(coalesce(title, '')); a text := lower(replace(coalesce(about, ''), '_', ' ')); p text := lower(coalesce(place, ''));
begin
  foreach w in array words loop
    names := public.also_called(w);
    if exists (select 1 from unnest(names) n where strpos(t, n) > 0) then continue;
    elsif exists (select 1 from unnest(names) n where strpos(p, n) > 0 or strpos(a, n) > 0) then best := least(best, 2);
    elsif exists (select 1 from regexp_split_to_table(t || ' ' || p || ' ' || a, '[^[:alnum:]]+') x where public.nearly(w, x)) then best := least(best, 1);
    else return 0; end if;
  end loop;
  return best;
end $$;

-- Best fit first, then running boosts, then newest. The apps add price, condition and so on, and ask for one page at a time.
create or replace function public.market_search(p_campus text, p_words text default '', p_area text default '') returns setof public.marketplace_listings language sql stable set search_path = '' as $$
  select m.* from public.marketplace_listings m, lateral (select public.search_fit(public.search_words(p_words), m.title, concat_ws(' ', m.category, m.description), m.location_text) f, public.search_fit(public.search_words(p_area), m.location_text, '', '') a) s
   where m.campus_id = p_campus and m.status in ('active', 'sold') and s.f > 0 and s.a > 0
   order by s.f desc, public.boosted_at(m) desc nulls last, m.created_at desc, m.id $$;
create or replace function public.housing_search(p_campus text, p_words text default '', p_area text default '') returns setof public.listings language sql stable set search_path = '' as $$
  select m.* from public.listings m, lateral (select public.search_fit(public.search_words(p_words), concat_ws(' ', m.title, m.lodge_name), concat_ws(' ', m.category, m.room_type, m.description, array_to_string(m.amenities, ' ')), concat_ws(' ', m.address, m.location)) f,
      public.search_fit(public.search_words(p_area), concat_ws(' ', m.address, m.location, m.lodge_name), '', '') a) s
   where m.campus_id = p_campus and m.status = 'active' and s.f > 0 and s.a > 0
   order by s.f desc, public.boosted_at(m) desc nulls last, m.created_at desc, m.id $$;
create or replace function public.service_search(p_campus text, p_words text default '', p_area text default '') returns setof public.campus_services language sql stable set search_path = '' as $$
  select m.* from public.campus_services m, lateral (select public.search_fit(public.search_words(p_words), m.title, concat_ws(' ', m.category, m.description, m.provider_name), m.location) f, public.search_fit(public.search_words(p_area), m.location, '', '') a) s
   where m.campus_id = p_campus and m.status = 'active' and s.f > 0 and s.a > 0
   order by s.f desc, public.boosted_at(m) desc nulls last, m.created_at desc, m.id $$;

-- The places people post from most, to tap instead of typing. "Close to Gandu Mosque, by the gate" → "Gandu Mosque"
create or replace function public.search_areas(p_campus text, p_section text) returns setof text language sql stable set search_path = '' as $$
  select initcap(a) from (
    select btrim(regexp_replace(split_part(lower(coalesce(place, '')), ',', 1), '^\s*((directly|just|very|close|near|next|opposite|behind|beside|by|after|before|around|along|off|to|the|inside|at)\s+)+', '')) a from (
      select location_text place from public.marketplace_listings where p_section = 'market' and campus_id = p_campus and status = 'active'
      union all select coalesce(nullif(address, ''), location) from public.listings where p_section = 'housing' and campus_id = p_campus and status = 'active') x) y
   where length(a) between 3 and 28 group by a order by count(*) desc, a limit 8 $$;

revoke all on function public.market_search(text, text, text), public.housing_search(text, text, text), public.service_search(text, text, text), public.search_areas(text, text) from public;
grant execute on function public.market_search(text, text, text), public.housing_search(text, text, text), public.service_search(text, text, text), public.search_areas(text, text) to anon, authenticated;

-- ── 2. Chat ─────────────────────────────────────────────────────────────────
-- Pictures and voice notes only, up to 10 MB. Who may send and open them is in storage_privacy.sql.
update storage.buckets set public = false, file_size_limit = 10485760,
  allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp', 'audio/*', 'video/webm', 'video/mp4', 'application/octet-stream'] where id = 'chat-media';

-- Offers. The amount people see comes from here, never from the message, and only these functions write it.
alter table public.offers add column if not exists message_id uuid references public.messages(id) on delete set null;
create index if not exists offers_chat on public.offers (conversation_id, created_at);
revoke insert, update, delete, truncate on public.offers from anon, authenticated;
revoke select on public.offers from anon;
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'offers') then
    alter publication supabase_realtime add table public.offers; -- people only get their own (see its read policy)
  end if;
end $$;

-- What the chat is about: whose it is and whether it's still open
create or replace function public.chat_listing(c public.conversations, OUT owner_id uuid, OUT open boolean) language sql stable security definer set search_path = '' as $$
  select l.owner_id, l.status = 'active' from public.listings l where c.listing_type = 'housing' and l.id::text = c.listing_id
  union all select m.seller_id, m.status = 'active' from public.marketplace_listings m where c.listing_type = 'marketplace' and m.id::text = c.listing_id limit 1 $$;
revoke all on function public.chat_listing(public.conversations) from public, anon, authenticated;

create or replace function public.make_offer(p_conversation uuid, p_amount bigint) returns uuid language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); c public.conversations; l record; msg uuid; made uuid;
begin
  select * into c from public.conversations where id = p_conversation and me in (participant_1, participant_2) for update;
  if c.id is null then raise exception 'This chat isn''t yours.' using errcode = '42501'; end if;
  select * into l from public.chat_listing(c);
  if l.owner_id is null or not l.open then raise exception 'This isn''t open to offers any more.' using errcode = 'P0001', hint = 'offer_closed'; end if;
  if l.owner_id = me then raise exception 'This is your own post. Only the other person can send an offer.' using errcode = 'P0001', hint = 'offer_own'; end if;
  if l.owner_id not in (c.participant_1, c.participant_2) then raise exception 'You can only make an offer to the seller.' using errcode = '42501'; end if;
  if p_amount is null or p_amount not between 1 and 1000000000 then raise exception 'Enter a valid amount.' using errcode = 'P0001', hint = 'offer_amount'; end if;
  if exists (select 1 from public.offers o where o.conversation_id = c.id and o.listing_id::text = c.listing_id and o.buyer_id = me and o.status in ('accepted', 'seller_confirmed', 'buyer_confirmed')) then
    raise exception 'Your offer was already accepted. Agree a place to meet.' using errcode = 'P0001', hint = 'offer_agreed';
  end if;
  if (select count(*) from public.offers o where o.conversation_id = c.id and o.buyer_id = me and o.created_at > now() - interval '1 hour') >= 10 then
    raise exception 'That''s a lot of offers. Wait for an answer first.' using errcode = 'P0001', hint = 'offer_limit';
  end if;
  update public.offers set status = 'cancelled' where conversation_id = c.id and listing_id::text = c.listing_id and buyer_id = me and status in ('pending', 'countered');
  insert into public.messages (conversation_id, sender_id, content) values (c.id, me, '[OFFER:' || p_amount || ']') returning id into msg;
  insert into public.offers (conversation_id, listing_id, listing_type, buyer_id, seller_id, amount, message_id) values (c.id, c.listing_id::uuid, c.listing_type, me, l.owner_id, p_amount, msg) returning id into made;
  return made;
end $$;

create or replace function public.answer_offer(p_offer uuid, p_yes boolean) returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); o public.offers; c public.conversations; l record; words text;
begin
  select * into c from public.conversations where id = (select conversation_id from public.offers where id = p_offer) for update;
  select * into o from public.offers where id = p_offer for update;
  if o.id is null or o.seller_id is distinct from me then raise exception 'Only the seller can answer an offer.' using errcode = '42501'; end if;
  if p_yes is null then raise exception 'Say yes or no.' using errcode = '22023'; end if;
  if o.status <> 'pending' then raise exception 'This offer has already been answered or changed.' using errcode = 'P0001', hint = 'offer_done'; end if;
  c.listing_id := o.listing_id::text; c.listing_type := o.listing_type; -- the chat may be about something newer by now
  select * into l from public.chat_listing(c);
  if p_yes and not coalesce(l.open, false) then raise exception 'You''ve closed this post, so you can''t accept offers on it.' using errcode = 'P0001', hint = 'offer_closed'; end if;
  update public.offers set status = case when p_yes then 'accepted' else 'declined' end where id = o.id;
  words := '₦' || to_char(o.amount, 'FM999,999,999,999');
  insert into public.messages (conversation_id, sender_id, content) values (o.conversation_id, me, case when p_yes then 'I accept your offer of ' || words || '. Let''s agree a place to meet.' else 'Sorry, I can''t accept ' || words || '.' end);
end $$;

create or replace function public.withdraw_offer(p_offer uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  update public.offers set status = 'cancelled' where id = p_offer and buyer_id = auth.uid() and status = 'pending';
  if not found then raise exception 'This offer has already been answered or changed.' using errcode = 'P0001', hint = 'offer_done'; end if;
end $$;

-- Phone numbers: only their owner can share one, per chat, and can take it back
create table if not exists public.phone_shares (
  conversation_id uuid not null references public.conversations(id) on delete cascade, user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(), primary key (conversation_id, user_id));
alter table public.phone_shares enable row level security;
revoke all on public.phone_shares from public, anon, authenticated;

create or replace function public.get_contact_phone(p_user uuid) returns text language plpgsql stable security definer set search_path to '' as $$
declare me uuid := auth.uid();
begin
  if me is null then return null; end if;
  if me = p_user or public.is_admin()
     or (public.block_problem(me, p_user) is null and (
       exists (select 1 from public.roommate_handshakes h where h.status = 'accepted' and ((h.sender_id = me and h.receiver_id = p_user) or (h.sender_id = p_user and h.receiver_id = me)))
       or exists (select 1 from public.phone_shares s join public.conversations c on c.id = s.conversation_id where s.user_id = p_user and me in (c.participant_1, c.participant_2) and p_user in (c.participant_1, c.participant_2))))
  then return (select coalesce(nullif(phone_number, ''), phone) from public.profiles where id = p_user); end if;
  return null;
end $$;

create or replace function public.share_number(p_conversation uuid, p_on boolean) returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid();
begin
  if not exists (select 1 from public.conversations where id = p_conversation and me in (participant_1, participant_2)) then raise exception 'This chat isn''t yours.' using errcode = '42501'; end if;
  if not coalesce(p_on, false) then delete from public.phone_shares where conversation_id = p_conversation and user_id = me; return; end if;
  if not exists (select 1 from public.profiles where id = me and coalesce(nullif(phone_number, ''), nullif(phone, '')) is not null) then
    raise exception 'Add your phone number to your profile first.' using errcode = 'P0001', hint = 'no_phone';
  end if;
  insert into public.phone_shares (conversation_id, user_id) values (p_conversation, me) on conflict do nothing;
  if found then insert into public.messages (conversation_id, sender_id, content) values (p_conversation, me, 'I shared my phone number with you. Tap the phone at the top to call me.'); end if;
end $$;

-- For the top of a chat: did I share mine, and theirs if they shared it
create or replace function public.chat_numbers(p_conversation uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare me uuid := auth.uid(); them uuid;
begin
  select case when participant_1 = me then participant_2 else participant_1 end into them from public.conversations where id = p_conversation and me in (participant_1, participant_2);
  if them is null then return null; end if;
  return jsonb_build_object('mine', exists (select 1 from public.phone_shares where conversation_id = p_conversation and user_id = me),
    'theirs', case when exists (select 1 from public.phone_shares where conversation_id = p_conversation and user_id = them) and public.block_problem(me, them) is null
      then (select coalesce(nullif(phone_number, ''), nullif(phone, '')) from public.profiles where id = them) end);
end $$;

revoke all on function public.make_offer(uuid, bigint), public.answer_offer(uuid, boolean), public.withdraw_offer(uuid), public.share_number(uuid, boolean), public.chat_numbers(uuid) from public, anon;
grant execute on function public.make_offer(uuid, bigint), public.answer_offer(uuid, boolean), public.withdraw_offer(uuid), public.share_number(uuid, boolean), public.chat_numbers(uuid) to authenticated;

-- ── 3. From student to host ─────────────────────────────────────────────────
-- verified_as: what they were already verified as, while a host application is being checked
alter table public.user_kyc add column if not exists verified_as text, add column if not exists host_refused_at timestamptz;

create or replace function public.guard_kyc()
returns trigger language plpgsql security definer set search_path = '' as $$
declare
  me uuid := auth.uid();
  f text;
begin
  if me is null then return new; end if; -- the server
  if tg_op = 'UPDATE' and current_setting('plaza.kyc_decision', true) = new.user_id::text then return new; end if; -- admin_set_kyc_status
  if new.user_id is distinct from me or (tg_op = 'UPDATE' and old.user_id is distinct from me) then
    raise exception 'You can only send your own documents.' using errcode = '42501';
  end if;

  if tg_op = 'INSERT' then new.verified_as := null; end if;
  if tg_op = 'UPDATE' then
    new.verified_as := old.verified_as;
    if old.status in ('approved', 'verified') and old.kind is distinct from 'host' and new.nin_url is distinct from old.nin_url and new.property_doc_url is distinct from old.property_doc_url then
      new.verified_as := coalesce(old.kind, 'student'); -- applying as a host. What they already have stays.
    elsif old.status in ('approved', 'verified') then
      raise exception 'You''re already verified.' using errcode = 'P0001', hint = 'kyc_already_verified';
    elsif old.status = 'pending' then
      raise exception 'Your documents are already being reviewed.' using errcode = 'P0001', hint = 'kyc_in_review';
    end if;
    -- A new try needs new photos. Columns the app didn't send keep their old value, so an unchanged one is from the last try.
    if new.nin_url = old.nin_url then new.nin_url := null; end if;
    if new.student_id_url = old.student_id_url then new.student_id_url := null; end if;
    if new.selfie_with_id_url = old.selfie_with_id_url then new.selfie_with_id_url := null; end if;
    if new.property_doc_url = old.property_doc_url then new.property_doc_url := null; end if;
    new.id := old.id;
    new.host_refused_at := null;
    new.created_at := old.created_at;
  end if;

  new.nin_url := public.kyc_file_path(new.nin_url);
  new.student_id_url := public.kyc_file_path(new.student_id_url);
  new.selfie_with_id_url := public.kyc_file_path(new.selfie_with_id_url);
  new.property_doc_url := public.kyc_file_path(new.property_doc_url);
  foreach f in array array[new.nin_url, new.student_id_url, new.selfie_with_id_url, new.property_doc_url] loop
    if f is not null and (split_part(f, '/', 1) <> me::text or not exists (
         select 1 from storage.objects o where o.bucket_id = 'verification-docs' and o.name = f)) then
      raise exception 'A photo didn''t upload. Please add it again.' using errcode = 'P0001', hint = 'kyc_missing_file';
    end if;
  end loop;

  new.matric_number := nullif(upper(regexp_replace(coalesce(new.matric_number, ''), '\s+', '', 'g')), '');
  new.kind := case
    when new.nin_url is not null and new.property_doc_url is not null then 'host'
    when new.student_id_url is not null and new.selfie_with_id_url is not null then 'student'
    when new.nin_url is not null and new.selfie_with_id_url is not null then 'resident' end;
  if new.kind is null then
    raise exception 'Please add all the photos we ask for.' using errcode = 'P0001', hint = 'kyc_incomplete';
  end if;
  if new.verified_as is not null and new.kind <> 'host' then
    raise exception 'You''re already verified.' using errcode = 'P0001', hint = 'kyc_already_verified';
  end if;
  if new.kind <> 'student' then
    new.matric_number := null;
  elsif length(coalesce(new.matric_number, '')) not between 4 and 40 then
    raise exception 'Please enter your matric number as it is on your ID.' using errcode = 'P0001', hint = 'kyc_matric';
  end if;

  new.status := 'pending';
  new.submitted_at := now();
  new.reviewed_at := null;
  new.reviewed_by := null;
  new.rejection_reason := null;
  new.documents_deleted_at := null;
  return new;
end $$;

create or replace function public.kyc_submitted()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or new.status <> 'pending' or (tg_op = 'UPDATE' and old.status = 'pending') then return new; end if;
  update public.profiles set verification_status = 'pending' where id = new.user_id and verification_status <> 'pending' and new.verified_as is null;
  perform public.plaza_notify(p.id, 'verification', 'New ID check waiting', 'Someone sent in documents. Review them in the admin panel.', '{}')
     from public.profiles p where p.role in ('admin', 'super_admin') and not p.is_suspended and p.id <> new.user_id;
  return new;
end $$;

create or replace function public.guard_profile_kyc()
returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or current_setting('plaza.kyc_decision', true) = new.id::text then return new; end if; -- the server, or admin_set_kyc_status
  if new.verification_status = 'pending' and (tg_op = 'INSERT' or old.verification_status <> 'pending')
     and ((tg_op = 'UPDATE' and old.is_verified) -- keeps the badge while a host application is checked
       or not exists (select 1 from public.user_kyc k where k.user_id = new.id and k.status = 'pending')) then
    new.verification_status := case when tg_op = 'INSERT' then 'unverified' else old.verification_status end;
  end if;
  if public.is_admin() then
    -- The other triggers let admins change anything, so this is the only stop for them
    if tg_op = 'UPDATE' then
      if new.is_verified is distinct from old.is_verified
         or (new.verification_status is distinct from old.verification_status and new.verification_status <> 'pending') then
        raise exception 'Use the ID review to change who is verified.' using errcode = '42501';
      end if;
      new.verified_at := old.verified_at;
      new.rejection_reason := old.rejection_reason;
    elsif (new.is_verified or new.verification_status in ('approved', 'verified'))
      and not exists (select 1 from public.profiles p where p.id = new.id) then -- an upsert of an existing profile is checked as an update
      raise exception 'Use the ID review to change who is verified.' using errcode = '42501';
    end if;
    return new;
  end if;
  if tg_op = 'UPDATE' and old.verification_status = 'pending' and new.full_name is distinct from old.full_name then
    raise exception 'You can''t change your name while your documents are being reviewed.' using errcode = 'P0001', hint = 'kyc_in_review';
  end if;
  return new;
end $$;

create or replace function public.admin_set_kyc_status(target_user_id uuid, new_status text, reason text default null, seen_submitted_at timestamptz default null)
returns void language plpgsql security definer set search_path = '' as $$
declare
  me public.profiles;
  k public.user_kyc;
  why text := nullif(left(trim(coalesce(reason, '')), 500), '');
begin
  select * into me from public.profiles where id = auth.uid();
  if not coalesce(public.is_admin(), false) or me.is_suspended then
    raise exception 'Only an admin can decide on ID checks.' using errcode = '42501';
  end if;
  if new_status = 'approved' then new_status := 'verified'; end if;
  if new_status not in ('verified', 'rejected', 'unverified') then
    raise exception 'Choose verified, rejected or unverified.' using errcode = '22023';
  end if;
  if target_user_id = me.id and new_status = 'verified' then
    raise exception 'You can''t approve your own ID check. Ask another admin.' using errcode = '42501';
  end if;
  if new_status = 'rejected' and why is null then
    raise exception 'Please give a reason, so they know what to fix.' using errcode = '22023';
  end if;

  select * into k from public.user_kyc where user_id = target_user_id for update;
  if new_status = 'verified' then
    if k.user_id is null or k.documents_deleted_at is not null or (k.nin_url is null and k.student_id_url is null) then
      raise exception 'There are no documents to approve.' using errcode = '22023';
    elsif k.status in ('approved', 'verified') then
      raise exception 'This person is already verified.' using errcode = '22023';
    end if;
  end if;
  if seen_submitted_at is not null and k.submitted_at is distinct from seen_submitted_at then
    raise exception 'They sent new documents since you opened this. Please look again.' using errcode = '40001';
  end if;

  perform set_config('plaza.kyc_decision', target_user_id::text, true);
  if new_status = 'rejected' and k.status = 'pending' and k.verified_as is not null then
    -- Only the host application is refused. They stay verified as before.
    update public.user_kyc set status = 'verified', kind = k.verified_as, verified_as = null, rejection_reason = why, host_refused_at = now(), reviewed_at = now(), reviewed_by = me.id where user_id = target_user_id;
    perform set_config('plaza.kyc_decision', '', true);
    insert into public.admin_audit_logs (admin_id, admin_name, action, target, target_user_id, category, details, created_at)
    values (me.id, coalesce(nullif(me.full_name, ''), 'Admin'), 'kyc_status_transition', target_user_id::text, target_user_id, 'Verification', jsonb_build_object('new_status', 'host refused', 'reason', why, 'kind', 'host')::text, now());
    return;
  end if;
  update public.profiles set
    verification_status = new_status,
    is_verified = (new_status = 'verified'),
    verified_at = case when new_status = 'verified' then now() end,
    rejection_reason = case when new_status = 'rejected' then why end
  where id = target_user_id;
  if not found then raise exception 'That person was not found.' using errcode = '22023'; end if;

  update public.user_kyc set
    status = new_status, verified_as = null, host_refused_at = null,
    rejection_reason = case when new_status = 'rejected' then why end,
    reviewed_at = now(), reviewed_by = me.id
  where user_id = target_user_id;
  perform set_config('plaza.kyc_decision', '', true);

  if new_status <> 'verified' then
    update public.listings set is_verified = false where owner_id = target_user_id and is_verified;
  elsif k.kind = 'host' then
    update public.listings set is_verified = true where owner_id = target_user_id and not coalesce(is_verified, false);
  end if;

  insert into public.admin_audit_logs (admin_id, admin_name, action, target, target_user_id, category, details, created_at)
  values (me.id, coalesce(nullif(me.full_name, ''), 'Admin'), 'kyc_status_transition', target_user_id::text, target_user_id, 'Verification',
          jsonb_build_object('new_status', new_status, 'reason', why, 'kind', k.kind)::text, now());
end $$;

create or replace function public.admin_kyc_review(target_user_id uuid)
returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare
  k public.user_kyc;
  w text[] := '{}';
  n int;
begin
  if not coalesce(public.is_admin(), false) then raise exception 'Only an admin can see ID checks.' using errcode = '42501'; end if;
  select * into k from public.user_kyc where user_id = target_user_id;
  if k.user_id is null then return null; end if;
  if target_user_id = auth.uid() then w := w || 'This is your own check. Another admin has to approve it.'::text; end if;
  if k.verified_as is not null then w := w || format('Already verified as a %s, now applying as a host. Refusing keeps their badge.', k.verified_as); end if;
  if k.matric_number is not null and exists (select 1 from public.user_kyc o where o.user_id <> k.user_id and upper(regexp_replace(o.matric_number, '\s+', '', 'g')) = k.matric_number) then
    w := w || 'Another account used the same matric number.'::text;
  end if;
  if k.kind = 'host' and k.selfie_with_id_url is null then
    w := w || 'No selfie was sent, so check the name on the ID and the property document with extra care.'::text;
  end if;
  select count(*) into n from public.admin_audit_logs a where a.target_user_id = k.user_id and a.action = 'kyc_status_transition' and a.details like '%"rejected"%';
  if n > 0 then w := w || format('Refused or revoked before: %s.', case when n = 1 then 'once' else n || ' times' end); end if;
  if exists (select 1 from public.profiles p where p.id = k.user_id and p.is_suspended) then w := w || 'This account is suspended.'::text; end if;
  return jsonb_build_object('kind', k.kind, 'status', k.status, 'submitted_at', k.submitted_at, 'documents_deleted_at', k.documents_deleted_at, 'warnings', to_jsonb(w));
end $$;

create or replace function public.console_decide_id(p_user uuid, p_ok boolean, p_reason text default null, p_seen timestamptz default null) returns void language plpgsql security definer set search_path = '' as $$
declare k text;
begin
  perform public.need_admin();
  if not p_ok then perform console.reason(p_reason); end if;
  perform set_config('plaza.logged', '1', true);
  perform public.admin_set_kyc_status(p_user, case when p_ok then 'verified' else 'rejected' end, p_reason, p_seen);
  select kind into k from public.user_kyc where user_id = p_user;
  if p_ok then insert into public.user_achievements (user_id, badge_id) values (p_user, case when k = 'host' then 'verified_vendor' else 'verified_student' end) on conflict do nothing;
  elsif not exists (select 1 from public.user_kyc where user_id = p_user and status in ('approved', 'verified')) then delete from public.user_achievements where user_id = p_user and badge_id in ('verified_student', 'verified_vendor'); end if;
end $$;

create or replace function public.trg_notify_kyc() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if new.status is not distinct from old.status then return new; end if;
  if old.status = 'pending' and old.verified_as is not null and new.kind is distinct from 'host' and new.status = 'verified' then
    perform public.plaza_notify(new.user_id, 'verification', 'Your host application needs another look', coalesce(new.rejection_reason, 'Please check your documents and send them again.') || ' You''re still verified as before.', '{"route":"/verification"}');
  elsif new.status in ('approved', 'verified') then
    perform public.plaza_notify(new.user_id, 'verification', case when new.kind = 'host' then 'You''re a verified host ✓' else 'You''re verified ✓' end,
      case when new.kind = 'host' then 'You can list places to rent now, and your badge shows on them.' else 'Your verified badge is now live on your profile.' end, '{"route":"/profile"}');
  elsif new.status = 'rejected' then
    perform public.plaza_notify(new.user_id, 'verification', 'Verification needs another look', coalesce(new.rejection_reason, 'Please check your documents and resubmit.'), '{"route":"/verification"}');
  end if;
  return new;
end $$;

-- ── 4. Events that are over ─────────────────────────────────────────────────
-- 'past' and not 'ended': 'ended' also means closed early, and then buyers may need their money back.
create or replace function public.event_money(p_event uuid default null)
returns table (event_id uuid, organizer_id uuid, title text, campus_id text, event_date timestamptz, tickets int, cancelled int, gross int, percent numeric, plaza_share int, organizer_share int, paid_out int, owed int, owed_tickets int, state text)
language sql stable security definer set search_path = '' as $$
  select m.event_id, m.organizer_id, coalesce(e.title, m.title), m.campus_id, e.event_date, m.tickets, m.cancelled, m.gross, m.percent, m.plaza_share, m.organizer_share, m.paid_out, m.owed, m.owed_tickets,
    case when m.owed = 0 then case when m.paid_out > 0 then 'paid' else 'nothing' end
      when coalesce(e.status, '') not in ('active', 'past') then 'check' -- closed or taken down: buyers may need their money back
      when e.event_date + interval '24 hours' > now() then 'waiting'
      when a.user_id is null then 'no_bank' else 'ready' end
  from (
    select s.event_id, max(s.organizer_id::text)::uuid organizer_id, max(s.event_title) title, max(s.campus_id) campus_id, max(s.percent) percent,
      count(*) filter (where s.live)::int tickets, count(*) filter (where not s.live)::int cancelled,
      coalesce(sum(s.gross) filter (where s.live), 0)::int gross, coalesce(sum(s.plaza_share) filter (where s.live), 0)::int plaza_share, coalesce(sum(s.organizer_share) filter (where s.live), 0)::int organizer_share,
      coalesce(sum(s.organizer_share) filter (where s.payout_id is not null), 0)::int paid_out,
      coalesce(sum(s.organizer_share) filter (where s.live and s.payout_id is null), 0)::int owed, (count(*) filter (where s.live and s.payout_id is null))::int owed_tickets
    from (select x.*, x.payout_id is not null or t.status is distinct from 'cancelled' as live from public.ticket_sales x left join public.event_tickets t on t.id = x.ticket_id
      where p_event is null or x.event_id = p_event) s group by s.event_id) m
  left join public.campus_events e on e.id = m.event_id left join public.payout_accounts a on a.user_id = m.organizer_id
$$;

create or replace function public.guard_past_event() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or public.is_admin() then return new; end if;
  if new.status = 'past' and old.status <> 'past' then new.status := old.status; end if; -- only the clock says so
  if old.status = 'past' and (new.status <> 'past' or new.event_date is distinct from old.event_date) then
    raise exception 'This event is over. Post a new one.' using errcode = 'P0001', hint = 'event_over';
  end if;
  return new;
end $$;
revoke all on function public.guard_past_event() from public, anon, authenticated;
create or replace trigger guard_past before update on public.campus_events for each row execute function public.guard_past_event();

create or replace function public.plaza_nightly() returns jsonb language plpgsql security definer set search_path to '' as $$
declare r jsonb;
begin
  r := public.check_old_posts((select hide_after from public.post_check_rule));
  update public.campus_events set status = 'past' where status = 'active' and event_date < now() - interval '12 hours'; -- the apps stop showing it then too
  perform public.prune_notifications();
  delete from public.app_faults where last_at < now() - interval '90 days';
  perform public.ask_to_clean_files();
  return r || jsonb_build_object('files_waiting', (select count(*) from public.files_to_remove));
end $$;
notify pgrst, 'reload schema';
