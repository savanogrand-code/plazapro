-- Posting and photos: what people can upload and what a post may say about itself (safe to run more than once). Run as supabase_admin.
--   1. Fixes uploads that are refused today: item photos kept on our own storage, lodge and item videos, study papers.
--   2. Adds the columns both apps send when posting a roommate request, and when posting an item with a video. Those posts fail today.
--   3. Photo and paper folders take only the right kind of file, up to a size, and only into the person's own folder.
--   4. People can't feature or boost their own post for free, back-date it, invent guest numbers, or put back what an admin removed.
--   5. A post needs a title, a price and a photo from Plaza's own storage, and one person can make 30 posts a day.
--   6. A buyer or tenant can't rewrite the seller's post.
--   7. Pictures saved on the old server open again when the same file is on this one.
-- Admins and the server (payments, tickets) are not limited by this.

alter table public.roommate_requests add column if not exists is_verified boolean not null default false;
alter table public.roommate_requests add column if not exists move_in_timeline text;
alter table public.roommate_requests add column if not exists room_type text;
alter table public.marketplace_listings add column if not exists video_url text;

-- ── Folders ─────────────────────────────────────────────
update storage.buckets set file_size_limit = 10485760, allowed_mime_types = array['image/jpeg','image/png','image/webp','image/heic','image/heif']
 where id in ('avatars', 'marketplace-photos');
-- The Android app keeps lodge videos next to the photos when the video folder refuses them
update storage.buckets set file_size_limit = 52428800, allowed_mime_types = array['image/jpeg','image/png','image/webp','image/heic','image/heif','video/mp4']
 where id = 'listing-photos';
update storage.buckets set file_size_limit = 52428800, allowed_mime_types = array['video/mp4'] where id = 'listing-videos';
update storage.buckets set file_size_limit = 52428800, allowed_mime_types = array['application/pdf','image/jpeg','image/png'] where id = 'academic-docs';

drop policy if exists "Authenticated users upload media assets" on storage.objects;
drop policy if exists "People upload to their own folder" on storage.objects;
create policy "People upload to their own folder" on storage.objects for insert to authenticated with check (
  (bucket_id in ('listing-photos', 'marketplace-photos', 'listing-videos', 'academic-docs', 'academic-vault')
    and (storage.foldername(name))[1] = auth.uid()::text)
  or (bucket_id = 'avatars' and (name like auth.uid()::text || '-%' or name like 'avatars/' || auth.uid()::text || '-%'))
  or (bucket_id = 'academic-vault' and public.is_admin()));
-- The upload itself needs to read the new file back
drop policy if exists "People see their own uploads" on storage.objects;
create policy "People see their own uploads" on storage.objects for select to authenticated using (
  bucket_id in ('marketplace-photos', 'listing-videos', 'academic-docs') and (storage.foldername(name))[1] = auth.uid()::text);

-- ── Posts ───────────────────────────────────────────────
create or replace function public.is_plaza_media(link text)
returns boolean language sql immutable set search_path = '' as $$
  select link ~ '^https://res\.cloudinary\.com/drjomxmbv/(image|video)/upload/[^?#[:space:]]+$'
      or link ~ '^https://api\.plazapro\.shop/storage/v1/object/public/(marketplace-photos|listing-photos|listing-videos)/[^?#[:space:]]+$'
$$;

-- About the person asking, and nobody else. Volatile so it counts the posts made a moment ago.
create or replace function public.my_posting_state(out full_name text, out avatar_url text, out is_verified boolean, out is_suspended boolean, out posts_today bigint)
language sql volatile security definer set search_path = '' as $$
  select p.full_name, p.avatar_url, coalesce(p.is_verified, false), coalesce(p.is_suspended, false),
    (select count(*) from public.listings where owner_id = p.id and created_at > now() - interval '1 day')
    + (select count(*) from public.marketplace_listings where seller_id = p.id and created_at > now() - interval '1 day')
    + (select count(*) from public.roommate_requests where user_id = p.id and created_at > now() - interval '1 day')
    + (select count(*) from public.campus_events where organizer_id = p.id and created_at > now() - interval '1 day')
  from public.profiles p where p.id = auth.uid()
$$;
revoke all on function public.my_posting_state() from public, anon;
grant execute on function public.my_posting_state() to authenticated;

create or replace function public.check_poster(out full_name text, out avatar_url text, out is_verified boolean)
language plpgsql volatile set search_path = '' as $$
declare s record;
begin
  select * into s from public.my_posting_state();
  if s.is_suspended then
    raise exception 'Your account is suspended, so you can''t post.' using errcode = 'P0001', hint = 'post_suspended';
  elsif s.posts_today >= 30 then
    raise exception 'You''ve reached today''s limit of 30 posts. Try again tomorrow.' using errcode = 'P0001', hint = 'post_limit';
  end if;
  full_name := s.full_name; avatar_url := s.avatar_url; is_verified := coalesce(s.is_verified, false);
end $$;

create or replace function public.check_media(links text[], before text[], what text default 'photo')
returns void language plpgsql immutable set search_path = '' as $$
declare l text;
begin
  if cardinality(links) > 12 then
    raise exception 'That''s too many photos.' using errcode = 'P0001', hint = 'post_photos';
  end if;
  foreach l in array coalesce(links, '{}') loop
    if l is null or not (l = any (coalesce(before, '{}')) or public.is_plaza_media(l)) then
      raise exception 'Please add the % from your phone or computer.', what using errcode = 'P0001', hint = 'post_photos';
    end if;
  end loop;
end $$;

-- Lodges and items. These run with the caller's own rights, so changes made by the server or by a database function
-- (payments, tickets, ID checks) arrive as another role and pass.
create or replace function public.guard_listing_post()
returns trigger language plpgsql set search_path = '' as $$
declare
  n jsonb := to_jsonb(new);
  o jsonb := case when tg_op = 'UPDATE' then to_jsonb(old) end;
  housing boolean := tg_table_name = 'listings';
  owner_col text := case when housing then 'owner_id' else 'seller_id' end;
  price_col text := case when housing then 'rent_amount' else 'price' end;
begin
  if current_user not in ('authenticated', 'anon') or public.is_admin() then return new; end if;

  if tg_op = 'INSERT' then
    perform public.check_poster();
    new.is_featured := false; new.featured_until := null; new.is_boosted := false; new.boost_expires_at := null; new.bumped_at := null;
    new.created_at := now();
    if new.status is null or new.status not in ('active', 'pending', 'archived') then new.status := 'active'; end if;
    if coalesce(cardinality(new.photos), 0) = 0 then
      raise exception 'Add at least one photo.' using errcode = 'P0001', hint = 'post_photos';
    end if;
  else
    if n -> owner_col is distinct from o -> owner_col then
      raise exception 'A post can''t be moved to someone else.' using errcode = '42501';
    end if;
    if o ->> owner_col is distinct from auth.uid()::text and (new.title, new.description, new.category, new.photos, new.campus_id, n -> price_col)
        is distinct from (old.title, old.description, old.category, old.photos, old.campus_id, o -> price_col) then
      raise exception 'Only the person who posted this can change it.' using errcode = '42501';
    end if;
    new.is_featured := old.is_featured; new.featured_until := old.featured_until; new.is_boosted := old.is_boosted;
    new.boost_expires_at := old.boost_expires_at; new.bumped_at := old.bumped_at; new.created_at := old.created_at;
    if new.status is distinct from old.status then
      if old.status in ('delisted', 'rejected') then
        raise exception 'Our team took this down, so it can''t be put back. Contact support if you think that''s wrong.' using errcode = 'P0001', hint = 'post_removed';
      elsif new.status in ('delisted', 'rejected') then
        new.status := 'archived';
      end if;
    end if;
    if cardinality(old.photos) > 0 and coalesce(cardinality(new.photos), 0) = 0 then
      raise exception 'Keep at least one photo.' using errcode = 'P0001', hint = 'post_photos';
    end if;
  end if;

  if n -> 'title' is distinct from o -> 'title' and length(btrim(coalesce(new.title, ''))) not between 3 and 120 then
    raise exception 'Give it a clear title.' using errcode = 'P0001', hint = 'post_title';
  end if;
  if n -> 'description' is distinct from o -> 'description' and length(new.description) > 5000 then
    raise exception 'That description is too long.' using errcode = 'P0001', hint = 'post_description';
  end if;
  if n -> price_col is distinct from o -> price_col and coalesce((n ->> price_col)::bigint, 0) not between 1 and 1000000000 then
    raise exception 'Enter a price above zero.' using errcode = 'P0001', hint = 'post_price';
  end if;
  if tg_op = 'INSERT' then
    perform public.check_media(new.photos, null);
    if coalesce(new.video_url, '') <> '' then perform public.check_media(array[new.video_url], null, 'video'); end if;
  else
    perform public.check_media(new.photos, old.photos);
    if coalesce(new.video_url, '') <> '' then perform public.check_media(array[new.video_url], array[old.video_url], 'video'); end if;
  end if;
  return new;
end $$;

create or replace function public.guard_roommate_post()
returns trigger language plpgsql set search_path = '' as $$
declare me record;
begin
  if current_user not in ('authenticated', 'anon') or public.is_admin() then return new; end if;
  if tg_op = 'INSERT' then
    select * into me from public.check_poster();
    new.user_name := coalesce(nullif(me.full_name, ''), 'Plaza member');
    new.user_avatar := me.avatar_url;
    new.is_verified := me.is_verified;
    new.created_at := now();
    if new.status not in ('active', 'closed') then new.status := 'active'; end if;
  else
    new.user_id := old.user_id; new.is_verified := old.is_verified; new.created_at := old.created_at;
  end if;
  -- Older versions of the app send nothing here when it's left empty
  new.preferred_location := coalesce(nullif(btrim(new.preferred_location), ''), 'Anywhere near campus');
  if new.budget_max < 0 or new.rent_split < 0 then
    raise exception 'Enter a budget above zero.' using errcode = 'P0001', hint = 'post_price';
  end if;
  if length(new.bio_note) > 2000 then
    raise exception 'That note is too long.' using errcode = 'P0001', hint = 'post_description';
  end if;
  perform public.check_media(new.photos, case when tg_op = 'UPDATE' then old.photos end);
  return new;
end $$;

create or replace function public.guard_event_post()
returns trigger language plpgsql set search_path = '' as $$
declare me record;
begin
  if current_user not in ('authenticated', 'anon') or public.is_admin() then return new; end if;
  new.banner_url := coalesce(new.banner_url, '');
  if tg_op = 'INSERT' then
    select * into me from public.check_poster();
    new.organizer_name := coalesce(nullif(me.full_name, ''), 'Plaza member');
    new.organizer_avatar := me.avatar_url;
    new.is_organizer_verified := me.is_verified;
    new.is_verified := false;
    new.attendees_count := 0;
    new.created_at := now();
    if new.event_date < now() - interval '1 day' then
      raise exception 'Pick a date that hasn''t passed.' using errcode = 'P0001', hint = 'post_date';
    end if;
  else
    new.organizer_id := old.organizer_id; new.is_organizer_verified := old.is_organizer_verified; new.is_verified := old.is_verified;
    new.attendees_count := old.attendees_count; new.created_at := old.created_at;
    if old.status = 'rejected' and new.status is distinct from old.status then
      raise exception 'Our team took this down, so it can''t be put back. Contact support if you think that''s wrong.' using errcode = 'P0001', hint = 'post_removed';
    end if;
  end if;
  if length(btrim(coalesce(new.title, ''))) not between 3 and 120 then
    raise exception 'Give it a clear title.' using errcode = 'P0001', hint = 'post_title';
  end if;
  if new.is_free then
    new.regular_price := 0; new.vip_price := 0;
  elsif new.regular_price <= 0 or new.vip_price < 0 then
    raise exception 'Enter a ticket price above zero.' using errcode = 'P0001', hint = 'post_price';
  end if;
  -- An admin checks an event before it can take money. The Android app already asks for this.
  if not new.is_free and new.status = 'active' and (tg_op = 'INSERT' or old.is_free or old.status <> 'active') then
    new.status := 'pending_approval';
  end if;
  -- The Android app's stock banner is on unsplash.com
  if new.banner_url <> '' and new.banner_url not like 'https://images.unsplash.com/%' then
    perform public.check_media(array[new.banner_url], case when tg_op = 'UPDATE' then array[old.banner_url] end);
  end if;
  return new;
end $$;

drop trigger if exists guard_post on public.listings;
create trigger guard_post before insert or update on public.listings for each row execute function public.guard_listing_post();
drop trigger if exists guard_post on public.marketplace_listings;
create trigger guard_post before insert or update on public.marketplace_listings for each row execute function public.guard_listing_post();
drop trigger if exists guard_post on public.roommate_requests;
create trigger guard_post before insert or update on public.roommate_requests for each row execute function public.guard_roommate_post();
drop trigger if exists guard_post on public.campus_events;
create trigger guard_post before insert or update on public.campus_events for each row execute function public.guard_event_post();

revoke insert, update, delete, truncate on public.listings, public.marketplace_listings, public.roommate_requests, public.campus_events from anon;
revoke truncate on public.listings, public.marketplace_listings, public.roommate_requests, public.campus_events from authenticated;

-- ── Pictures saved on the old server ────────────────────
create or replace function pg_temp.moved(link text) returns text language sql as $$
  select case when exists (select 1 from storage.objects o where o.bucket_id || '/' || o.name = regexp_replace(link, '^https://[a-z0-9]+\.supabase\.co/storage/v1/object/public/', ''))
    then regexp_replace(link, '^https://[a-z0-9]+\.supabase\.co/', 'https://api.plazapro.shop/') else link end
$$;
update public.listings t set photos = (select array_agg(pg_temp.moved(p) order by i) from unnest(t.photos) with ordinality u(p, i))
 where array_to_string(photos, ' ') ~ '\.supabase\.co/';
update public.marketplace_listings t set photos = (select array_agg(pg_temp.moved(p) order by i) from unnest(t.photos) with ordinality u(p, i))
 where array_to_string(photos, ' ') ~ '\.supabase\.co/';
update public.profiles set avatar_url = pg_temp.moved(avatar_url) where avatar_url ~ '\.supabase\.co/';
update public.roommate_requests set user_avatar = pg_temp.moved(user_avatar) where user_avatar ~ '\.supabase\.co/';

do $$
begin
  if exists (select 1 from pg_policies where schemaname = 'storage' and tablename = 'objects' and cmd in ('INSERT', 'ALL') and policyname not in
      ('People upload to their own folder', 'Chat files: people in the chat upload', 'Users upload own KYC documents')) then
    raise exception 'Unexpected upload rules, nothing was changed: %', (select string_agg(policyname, ', ') from pg_policies
      where schemaname = 'storage' and tablename = 'objects' and cmd in ('INSERT', 'ALL'));
  end if;
  raise notice 'All applied.';
end $$;
