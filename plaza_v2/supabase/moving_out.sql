-- Moving out sales, rooms someone can take over, and the Friday Drop.
-- Needs come_back.sql and launch_sections.sql first. Safe to run again. The Friday Drop starts switched off on every campus.
--   bash apply_v2.sh moving_out.sql

create or replace function public.lagos_today() returns date language sql stable set search_path = '' as $$ select (now() at time zone 'Africa/Lagos')::date $$;

-- ── 1. Moving out sale ───────────────────────────────────────────────────────
-- One page for a whole room. Each thing in it is an ordinary market item, so chats, offers, search and reports work as they do now.
create table if not exists public.moving_sales (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  campus_id text not null references public.campuses (id),
  pickup_day date not null,
  location text check (length(location) <= 60),
  description text check (length(description) <= 300),
  all_price int check (all_price between 1 and 100000000), -- for everything together
  status text not null default 'active' check (status in ('active', 'closed', 'rejected')), -- rejected: the team took it down
  down_items uuid[], -- what went down with it, so the same things come back
  created_at timestamptz not null default now()
);
create index if not exists moving_open_idx on public.moving_sales (campus_id, pickup_day) where status = 'active';
create index if not exists moving_mine on public.moving_sales (user_id, created_at desc);
alter table public.marketplace_listings add column if not exists sale_id uuid references public.moving_sales (id) on delete set null;
create index if not exists listings_of_sale on public.marketplace_listings (sale_id) where sale_id is not null;

create table if not exists public.moving_asks (
  sale_id uuid not null references public.moving_sales (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (sale_id, user_id)
);
create index if not exists moving_asks_user on public.moving_asks (user_id, created_at);
alter table public.moving_sales enable row level security;
alter table public.moving_asks enable row level security;
revoke all on public.moving_sales, public.moving_asks from public, anon, authenticated;

-- An item joins only its own seller's sale, while that sale is up
create or replace function public.guard_sale_item() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null or new.sale_id is null or (tg_op = 'UPDATE' and new.sale_id is not distinct from old.sale_id) then return new; end if;
  perform 1 from public.moving_sales s where s.id = new.sale_id and s.user_id = new.seller_id and s.user_id = auth.uid() and s.status = 'active' and s.pickup_day >= public.lagos_today() for update;
  if not found then raise exception 'That moving out sale has ended.' using errcode = 'P0001', hint = 'post_sale'; end if;
  if (select count(*) from public.marketplace_listings m where m.sale_id = new.sale_id) >= 30 then
    raise exception 'A sale can hold 30 things.' using errcode = 'P0001', hint = 'post_sale';
  end if;
  return new;
end $$;
drop trigger if exists guard_sale_item on public.marketplace_listings;
create trigger guard_sale_item before insert or update of sale_id on public.marketplace_listings for each row when (new.sale_id is not null) execute function public.guard_sale_item();

create or replace function public.moving_json(s public.moving_sales) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', s.id, 'campus_id', s.campus_id, 'pickup_day', s.pickup_day, 'area', s.location, 'note', s.description, 'created_at', s.created_at,
    'state', case when s.status = 'rejected' then 'down' when s.status = 'closed' then 'closed' when s.pickup_day < public.lagos_today() then 'over' else 'live' end,
    'left', x.n, 'sold', x.sold, 'total', x.total, 'photos', coalesce(to_jsonb(x.photos), '[]'), 'names', coalesce(to_jsonb(x.names), '[]'),
    'all_price', case when x.sold = 0 and s.all_price < x.total then s.all_price end, -- once something has gone, the price for everything no longer fits
    'user_id', p.id, 'name', coalesce(p.full_name, 'Plaza member'), 'photo', p.avatar_url, 'verified', coalesce(p.is_verified, false))
  from public.profiles p, lateral (
    select count(*) filter (where m.status = 'active') n, count(*) filter (where m.status = 'sold') sold, coalesce(sum(m.price) filter (where m.status = 'active'), 0) total,
      (array_agg(m.photos[1] order by m.price desc, m.id) filter (where m.status = 'active' and m.photos[1] is not null))[1:4] photos,
      (array_agg(m.title order by m.price desc, m.id) filter (where m.status = 'active'))[1:6] names
    from public.marketplace_listings m where m.sale_id = s.id) x
  where p.id = s.user_id
$$;

create or replace function public.moving_open(s public.moving_sales) returns boolean language sql stable security definer set search_path = '' as $$
  select s.status = 'active' and s.pickup_day >= public.lagos_today() and s.campus_id in (select public.visible_campuses('market'))
    and exists (select 1 from public.profiles p where p.id = s.user_id and not coalesce(p.is_suspended, false))
    and exists (select 1 from public.marketplace_listings m where m.sale_id = s.id and m.status = 'active')
    and (auth.uid() is null or public.block_problem(auth.uid(), s.user_id) is null)
$$;

create or replace function public.moving_out(p_campus text, p_from int default 0, p_limit int default 24) returns setof jsonb language sql stable security definer set search_path = '' as $$
  select public.moving_json(s) from public.moving_sales s where s.campus_id = p_campus and s.status = 'active' and s.pickup_day >= public.lagos_today() and public.moving_open(s)
   order by s.created_at desc, s.id offset greatest(p_from, 0) limit least(greatest(p_limit, 1), 50)
$$;

-- The page: the sale and everything in it that is up or sold
create or replace function public.moving_one(p_id uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select public.moving_json(s) || jsonb_build_object('asks', case when s.user_id = auth.uid() then (select count(*) from public.moving_asks a where a.sale_id = s.id) end,
    'asked', exists (select 1 from public.moving_asks a where a.sale_id = s.id and a.user_id = auth.uid()),
    'items', coalesce((select jsonb_agg(jsonb_build_object('id', m.id, 'seller_id', m.seller_id, 'title', m.title, 'description', m.description, 'price', m.price, 'condition', m.condition, 'category', m.category, 'photos', m.photos,
        'video_url', m.video_url, 'location_text', m.location_text, 'status', m.status, 'featured_until', m.featured_until, 'campus_id', m.campus_id, 'sale_id', m.sale_id, 'created_at', m.created_at) order by m.status = 'sold', m.price desc, m.id)
      from public.marketplace_listings m where m.sale_id = s.id and m.status in ('active', 'sold')), '[]'))
  from public.moving_sales s where s.id = p_id and (s.user_id = auth.uid() or public.moving_open(s))
$$;

create or replace function public.my_moving() returns jsonb language sql stable security definer set search_path = '' as $$
  select public.moving_json(s) from public.moving_sales s where s.user_id = auth.uid() and s.status = 'active' and s.pickup_day >= public.lagos_today()
    and exists (select 1 from public.marketplace_listings m where m.sale_id = s.id and m.status in ('active', 'sold')) order by s.created_at desc limit 1
$$;

create or replace function public.check_moving(p_day date, p_area text, p_note text, p_all int) returns void language plpgsql stable set search_path = '' as $$
begin
  if p_day is null or p_day not between public.lagos_today() and public.lagos_today() + 90 then raise exception 'Choose a pickup day in the next 3 months.' using errcode = 'P0001', hint = 'post_day'; end if;
  if length(btrim(p_area)) > 60 then raise exception 'Keep the area under 60 letters.' using errcode = 'P0001', hint = 'post_area'; end if;
  if length(btrim(p_note)) > 300 then raise exception 'Keep the note under 300 letters.' using errcode = 'P0001', hint = 'post_note'; end if;
  if p_all is not null and p_all not between 1 and 100000000 then raise exception 'Check the price for everything.' using errcode = 'P0001', hint = 'post_price'; end if;
end $$;

create or replace function public.open_moving(p_day date, p_area text, p_note text, p_all int, out sale uuid, out campus text) language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'Sign in to post.' using errcode = '42501', hint = 'sign_in'; end if;
  perform public.check_moving(p_day, p_area, p_note, p_all);
  select coalesce(p.campus_id, 'fulafia') into campus from public.profiles p where p.id = me;
  perform pg_advisory_xact_lock(hashtext('moving' || me));
  select s.id into sale from public.moving_sales s where s.user_id = me and s.status = 'active' and s.pickup_day >= public.lagos_today() order by s.created_at desc limit 1;
  if sale is not null and exists (select 1 from public.marketplace_listings m where m.sale_id = sale and m.status in ('active', 'pending', 'pending_approval')) then
    raise exception 'You already have a moving out sale up. Add to that one.' using errcode = 'P0001', hint = 'post_sale_open';
  end if;
  update public.moving_sales s set status = 'closed' where s.id = sale; -- nothing left in it
  insert into public.moving_sales (user_id, campus_id, pickup_day, location, description, all_price) values (me, campus, p_day, nullif(btrim(p_area), ''), nullif(btrim(p_note), ''), p_all) returning id into sale;
end $$;

-- All or nothing. The items go in with the seller's own rights, so every rule for a market item counts here too.
create or replace function public.post_moving(p_day date, p_items jsonb, p_area text default null, p_note text default null, p_all int default null) returns uuid language plpgsql set search_path = '' as $$
declare o record; n int; worth bigint;
begin
  n := case when jsonb_typeof(p_items) = 'array' then jsonb_array_length(p_items) else 0 end;
  if n not between 2 and 20 then raise exception 'Add between 2 and 20 things.' using errcode = 'P0001', hint = 'post_items'; end if;
  select * into o from public.open_moving(p_day, p_area, p_note, p_all);
  select sum(x.price) into worth from jsonb_to_recordset(p_items) x(price int);
  if p_all >= worth then raise exception 'The price for everything should be lower than the prices added up.' using errcode = 'P0001', hint = 'post_price'; end if;
  insert into public.marketplace_listings (seller_id, campus_id, sale_id, title, description, price, condition, category, photos, location_text, status)
    select auth.uid(), o.campus, o.sale, btrim(x.title), coalesce(x.description, ''), x.price, coalesce(x.condition, 'used'), coalesce(x.category, 'other'), x.photos, nullif(btrim(p_area), ''), 'active'
      from jsonb_to_recordset(p_items) x(title text, description text, price int, condition text, category text, photos text[]);
  return o.sale;
end $$;

create or replace function public.change_moving(p_id uuid, p_day date, p_area text default null, p_note text default null, p_all int default null) returns void language plpgsql security definer set search_path = '' as $$
begin
  perform public.check_moving(p_day, p_area, p_note, p_all);
  update public.moving_sales set pickup_day = p_day, location = nullif(btrim(p_area), ''), description = nullif(btrim(p_note), ''), all_price = p_all where id = p_id and user_id = auth.uid() and status = 'active';
  if not found then raise exception 'That moving out sale has ended.' using errcode = 'P0001', hint = 'post_sale'; end if;
end $$;

-- What's left stays in the market ('keep'), comes down ('down'), or went to one buyer ('sold')
create or replace function public.end_moving(p_id uuid, p_left text) returns void language plpgsql security definer set search_path = '' as $$
begin
  if p_left is null or p_left not in ('keep', 'down', 'sold') then raise exception 'Say what happens to the things that are left.' using errcode = '22023'; end if;
  update public.moving_sales set status = 'closed' where id = p_id and user_id = auth.uid() and status = 'active';
  if not found then return; end if;
  if p_left <> 'keep' then
    update public.marketplace_listings set status = case p_left when 'sold' then 'sold' else 'archived' end where sale_id = p_id and seller_id = auth.uid() and status = 'active';
  end if;
end $$;

-- "I'll take everything": opens the chat with the seller and says so there, once
create or replace function public.ask_for_all(p_id uuid) returns uuid language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); s public.moving_sales; j jsonb; why text; chat uuid; first uuid; n int; names text;
begin
  if me is null then raise exception 'Sign in to message the seller.' using errcode = '42501', hint = 'sign_in'; end if;
  perform public.check_poster();
  select * into s from public.moving_sales where id = p_id;
  if s.id is null then raise exception 'This sale is no longer on Plaza.' using errcode = 'P0001', hint = 'moving_gone'; end if;
  if s.user_id = me then raise exception 'This is your own sale.' using errcode = 'P0001', hint = 'moving_own'; end if;
  why := public.block_problem(me, s.user_id);
  if why is not null then raise exception '%', why using errcode = 'P0001', hint = 'blocked'; end if;
  if not public.moving_open(s) then raise exception 'This sale has ended.' using errcode = 'P0001', hint = 'moving_gone'; end if;
  perform pg_advisory_xact_lock(hashtext('movingask' || me));
  if (select count(*) from public.moving_asks a where a.user_id = me and a.created_at > now() - interval '1 day') >= 10 and not exists (select 1 from public.moving_asks a where a.sale_id = p_id and a.user_id = me) then
    raise exception 'You''ve asked for a lot today. Try again tomorrow.' using errcode = 'P0001', hint = 'moving_limit';
  end if;
  j := public.moving_json(s); n := (j ->> 'left')::int;
  select m.id into first from public.marketplace_listings m where m.sale_id = p_id and m.status = 'active' order by m.price desc, m.id limit 1;
  select string_agg(x, ', ' order by i) into names from jsonb_array_elements_text(j -> 'names') with ordinality v(x, i) where i <= 3;
  select c.id into chat from public.conversations c where (c.participant_1 = me and c.participant_2 = s.user_id) or (c.participant_1 = s.user_id and c.participant_2 = me) order by c.last_message_at desc nulls last limit 1;
  if chat is null then
    insert into public.conversations (listing_id, listing_type, participant_1, participant_2) values (first::text, 'marketplace', least(me, s.user_id), greatest(me, s.user_id)) returning id into chat;
  else
    update public.conversations set listing_id = first::text, listing_type = 'marketplace' where id = chat and listing_id is distinct from first::text;
  end if;
  insert into public.moving_asks (sale_id, user_id) values (p_id, me) on conflict do nothing;
  if found then
    insert into public.messages (conversation_id, sender_id, content) values (chat, me, 'I want everything in your moving out sale: ' || names || case when n > 3 then ' and ' || n - 3 || ' more' else '' end
      || coalesce(', for ₦' || to_char((j ->> 'all_price')::int, 'FM999,999,999'), '') || '. Is it all still there?');
  end if;
  return chat;
end $$;

create or replace function public.moving_down(p_id uuid, p_down boolean) returns void language plpgsql security definer set search_path = '' as $$
declare s public.moving_sales;
begin
  select * into s from public.moving_sales where id = p_id for update;
  if p_down and s.status <> 'rejected' then
    update public.moving_sales set status = 'rejected', down_items = (select array_agg(m.id) from public.marketplace_listings m where m.sale_id = p_id and m.status = 'active') where id = p_id returning * into s;
    update public.marketplace_listings set status = 'delisted' where id = any (s.down_items);
  elsif not p_down and s.status = 'rejected' then
    update public.moving_sales set status = 'active', down_items = null where id = p_id;
    update public.marketplace_listings set status = 'active' where id = any (s.down_items) and status = 'delisted';
  end if;
end $$;

-- ── 2. Take over a room ──────────────────────────────────────────────────────
-- Someone leaving early hands over the months that are paid. It waits until the landlord agrees: a host on Plaza says so here, anyone else is called by the team.
alter table public.listings add column if not exists takeover_from date;
alter table public.listings add column if not exists takeover_until date; -- the rent is paid until this day. Set only on rooms to take over
create table if not exists public.room_takeovers (
  listing_id uuid primary key references public.listings (id) on delete cascade,
  landlord_user uuid references public.profiles (id) on delete set null,
  landlord_name text check (length(landlord_name) <= 80),
  landlord_phone text, -- only for the team to call, and cleared once it's decided
  agreed_by text check (agreed_by in ('host', 'team')),
  agreed_at timestamptz,
  refused_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists takeover_host on public.room_takeovers (landlord_user) where landlord_user is not null;
alter table public.room_takeovers enable row level security;
revoke all on public.room_takeovers from public, anon, authenticated;

drop policy if exists "Takeover not over" on public.listings;
create policy "Takeover not over" on public.listings as restrictive for select
  using (takeover_until is null or takeover_until >= public.lagos_today() or auth.uid() = owner_id or auth.uid() = tenant_id or (select public.is_admin()));

-- What the landlord agreed to stays as it was. Words, photos and price can change.
create or replace function public.guard_takeover() returns trigger language plpgsql set search_path = '' as $$
begin
  if current_user not in ('authenticated', 'anon') then return new; end if;
  if tg_op = 'INSERT' then new.takeover_from := null; new.takeover_until := null; if new.rent_period = 'takeover' then new.rent_period := 'yearly'; end if; return new; end if;
  new.takeover_from := old.takeover_from; new.takeover_until := old.takeover_until;
  if old.takeover_until is not null then
    new.rent_period := old.rent_period; new.category := old.category; new.address := old.address; new.location := old.location; new.lodge_name := old.lodge_name;
    new.latitude := old.latitude; new.longitude := old.longitude; new.campus_id := old.campus_id; new.owner_id := old.owner_id;
  elsif new.rent_period = 'takeover' then new.rent_period := old.rent_period;
  end if;
  return new;
end $$;
drop trigger if exists guard_takeover on public.listings;
create trigger guard_takeover before insert or update on public.listings for each row execute function public.guard_takeover();

create or replace function public.takeover_decided() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  update public.room_takeovers set landlord_phone = null, agreed_at = case when new.status = 'active' then coalesce(agreed_at, now()) else agreed_at end,
    agreed_by = case when new.status = 'active' then coalesce(agreed_by, 'team') else agreed_by end where listing_id = new.id;
  return null;
end $$;
drop trigger if exists takeover_decided on public.listings;
create trigger takeover_decided after update of status on public.listings for each row when (new.takeover_until is not null and old.status = 'pending_approval' and new.status <> 'pending_approval') execute function public.takeover_decided();

create or replace function public.is_host(p_user uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.user_kyc k join public.profiles p on p.id = k.user_id where k.user_id = p_user and k.kind = 'host' and k.status in ('approved', 'verified') and p.is_verified and not coalesce(p.is_suspended, false))
$$;

-- Lodges on my campus whose host is verified, also the ones that are rented: the person asking probably lives there
create or replace function public.lodges_here(p_words text) returns table (id uuid, title text, place text, photo text) language sql stable security definer set search_path = '' as $$
  select l.id, l.title, coalesce(nullif(l.address, ''), l.location), l.photos[1]
    from public.listings l, lateral (select public.search_fit(public.search_words(p_words), concat_ws(' ', l.title, l.lodge_name), '', concat_ws(' ', l.address, l.location)) f) s
   where auth.uid() is not null and cardinality(public.search_words(p_words)) > 0 and l.campus_id = (select coalesce(p.campus_id, 'fulafia') from public.profiles p where p.id = auth.uid())
     and l.status in ('active', 'rented') and l.takeover_until is null and l.owner_id <> auth.uid() and s.f > 0 and public.is_host(l.owner_id)
   order by s.f desc, l.created_at desc limit 8
$$;

create or replace function public.post_takeover(p_title text, p_category text, p_price int, p_from date, p_until date, p_address text, p_photos text[], p_about text default '', p_amenities text[] default '{}', p_video text default null,
  p_lodge uuid default null, p_landlord text default null, p_phone text default null, p_lat double precision default null, p_lng double precision default null) returns uuid
language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); campus text; r record; home public.listings; host uuid; tel text; new_id uuid; today date := public.lagos_today(); my_name text;
begin
  if me is null then raise exception 'Sign in to post.' using errcode = '42501', hint = 'sign_in'; end if;
  select c.full_name into my_name from public.check_poster() c;
  select coalesce(p.campus_id, 'fulafia') into campus from public.profiles p where p.id = me;
  if not exists (select 1 from public.campuses c where c.id = campus and c.is_active) then raise exception 'That campus is not open on Plaza yet.' using errcode = 'P0001', hint = 'campus_not_open'; end if;
  select * into r from public.posting_problem('housing', campus);
  if r.hint is not null and r.hint <> 'need_hosts' then raise exception '%', r.message using errcode = 'P0001', hint = r.hint; end if; -- the landlord's yes stands in for being a host
  if length(btrim(coalesce(p_title, ''))) not between 5 and 120 then raise exception 'Give it a clear title.' using errcode = 'P0001', hint = 'post_title'; end if;
  if length(p_about) > 2000 then raise exception 'That description is too long.' using errcode = 'P0001', hint = 'post_description'; end if;
  if p_category is null or p_category not in ('hostel', 'self_contained', 'single_room', 'apartment') then raise exception 'Choose what kind of room it is.' using errcode = 'P0001', hint = 'post_category'; end if;
  if p_price is null or p_price not between 1 and 100000000 then raise exception 'Enter a price above zero.' using errcode = 'P0001', hint = 'post_price'; end if;
  if p_from is null or p_from not between today - 31 and today + 120 then raise exception 'Choose a move-in day in the next 4 months.' using errcode = 'P0001', hint = 'post_day'; end if;
  if p_until is null or p_until < greatest(p_from, today) + 20 or p_until > today + 730 then raise exception 'The rent should still have at least 3 weeks to run, and 2 years at most.' using errcode = 'P0001', hint = 'post_until'; end if;
  if length(btrim(coalesce(p_address, ''))) not between 3 and 160 then raise exception 'Say where the room is.' using errcode = 'P0001', hint = 'post_address'; end if;
  if coalesce(cardinality(p_photos), 0) = 0 then raise exception 'Add at least one photo.' using errcode = 'P0001', hint = 'post_photos'; end if;
  perform public.check_media(p_photos, null);
  if coalesce(p_video, '') <> '' then perform public.check_media(array[p_video], null, 'video'); end if;
  if cardinality(p_amenities) > 20 or exists (select 1 from unnest(p_amenities) a where length(a) > 30) then raise exception 'Choose what it has from the list.' using errcode = 'P0001', hint = 'post_amenities'; end if;

  if p_lodge is not null then
    select * into home from public.listings l where l.id = p_lodge and l.campus_id = campus and l.status in ('active', 'rented') and l.takeover_until is null;
    if home.id is null or home.owner_id = me or not public.is_host(home.owner_id) then raise exception 'We can''t ask that landlord here. Type their name and number instead.' using errcode = 'P0001', hint = 'post_landlord'; end if;
    host := home.owner_id;
  else
    tel := regexp_replace(regexp_replace(coalesce(p_phone, ''), '\D', '', 'g'), '^234', '0');
    if length(btrim(coalesce(p_landlord, ''))) not between 2 and 80 then raise exception 'Who is the landlord or caretaker?' using errcode = 'P0001', hint = 'post_landlord'; end if;
    if tel !~ '^0[789][01]\d{8}$' then raise exception 'Check the landlord''s phone number.' using errcode = 'P0001', hint = 'post_phone'; end if;
    if exists (select 1 from public.profiles p where p.id = me and regexp_replace(regexp_replace(coalesce(p.phone_number, ''), '\D', '', 'g'), '^234', '0') = tel) then
      raise exception 'That''s your own number. We need your landlord''s.' using errcode = 'P0001', hint = 'post_phone';
    end if;
  end if;

  perform pg_advisory_xact_lock(hashtext('takeover' || me));
  if exists (select 1 from public.listings l where l.owner_id = me and l.takeover_until >= today and l.status in ('active', 'pending', 'pending_approval')) then
    raise exception 'You already have a room up for someone to take over.' using errcode = 'P0001', hint = 'post_takeover_open';
  end if;
  if (select count(*) from public.listings l where l.owner_id = me and l.takeover_until is not null and l.created_at > now() - interval '7 days') >= 3 then
    raise exception 'You''ve listed rooms a few times this week. Try again in some days.' using errcode = 'P0001', hint = 'post_limit';
  end if;
  insert into public.listings (owner_id, campus_id, title, description, category, rent_amount, rent_period, address, latitude, longitude, amenities, photos, video_url, lodge_name, availability_date, takeover_from, takeover_until, status)
    values (me, campus, btrim(p_title), btrim(coalesce(p_about, '')), p_category, p_price, 'takeover', btrim(p_address), coalesce(p_lat, home.latitude), coalesce(p_lng, home.longitude), coalesce(p_amenities, '{}'), p_photos, nullif(p_video, ''), home.lodge_name, p_from, p_from, p_until, 'pending_approval')
    returning id into new_id;
  insert into public.room_takeovers (listing_id, landlord_user, landlord_name, landlord_phone) values (new_id, host, case when host is null then btrim(p_landlord) end, tel);
  if host is not null then
    perform public.plaza_notify(host, 'system', 'Do you agree to this?', coalesce(my_name, 'Someone') || ' wants another person to take over their room at ' || home.title || '. Tap to answer.', jsonb_build_object('route', '/takeover/' || new_id));
  end if;
  return new_id;
end $$;

-- For the person leaving and for the host who is asked
create or replace function public.takeover(p_id uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', l.id, 'title', l.title, 'about', l.description, 'photo', l.photos[1], 'price', l.rent_amount, 'from', l.takeover_from, 'until', l.takeover_until, 'address', l.address, 'mine', l.owner_id = auth.uid(),
    'asks_host', t.landlord_user is not null, 'landlord', case when l.owner_id = auth.uid() then coalesce(t.landlord_name, h.full_name) end, 'owner_id', l.owner_id, 'name', coalesce(p.full_name, 'Plaza member'), 'avatar', p.avatar_url,
    'state', case when l.status = 'pending_approval' and t.agreed_at is not null then 'checking' when l.status = 'pending_approval' then 'waiting' when t.refused_at is not null then 'refused' when l.status = 'active' and l.takeover_until >= public.lagos_today() then 'live'
      when l.status in ('rejected', 'delisted') then 'down' else 'closed' end)
  from public.listings l join public.room_takeovers t on t.listing_id = l.id left join public.profiles p on p.id = l.owner_id left join public.profiles h on h.id = t.landlord_user
  where l.id = p_id and auth.uid() in (l.owner_id, t.landlord_user)
$$;

create or replace function public.answer_takeover(p_id uuid, p_yes boolean) returns void language plpgsql security definer set search_path = '' as $$
declare l public.listings; waits boolean;
begin
  select x.* into l from public.listings x join public.room_takeovers t on t.listing_id = x.id where x.id = p_id and t.landlord_user = auth.uid() and t.agreed_at is null and x.status = 'pending_approval' for update of x;
  if l.id is null or p_yes is null then raise exception 'There''s nothing to answer here any more.' using errcode = 'P0001', hint = 'takeover_gone'; end if;
  if not public.is_host(auth.uid()) then raise exception 'Only verified hosts can answer this.' using errcode = '42501'; end if;
  if p_yes then
    update public.room_takeovers set agreed_at = now(), agreed_by = 'host' where listing_id = p_id;
    select s.approval = 'every' into waits from public.sections s where s.campus_id = l.campus_id and s.section = 'housing';
    if not coalesce(waits, false) then update public.listings set status = 'active', created_at = now() where id = p_id; end if;
  else
    update public.room_takeovers set refused_at = now() where listing_id = p_id;
    update public.listings set status = 'archived' where id = p_id;
  end if;
  perform public.plaza_notify(l.owner_id, 'system', case when not p_yes then 'Your landlord said no' when waits then 'Your landlord agreed' else 'Your room is up' end,
    case when not p_yes then 'Talk to them first. "' || l.title || '" isn''t on Plaza.' when waits then 'Our team checks it next.' else 'Your landlord agreed. People can see "' || l.title || '" now.' end,
    jsonb_build_object('route', case when p_yes and not coalesce(waits, false) then '/housing/' else '/takeover/' end || p_id));
end $$;

-- Taking it back while it waits, or putting it up again after the landlord has agreed
create or replace function public.set_takeover(p_id uuid, p_up boolean) returns void language plpgsql security definer set search_path = '' as $$
declare l public.listings; t public.room_takeovers; r record;
begin
  select * into l from public.listings where id = p_id and owner_id = auth.uid() and takeover_until is not null for update;
  select * into t from public.room_takeovers where listing_id = p_id;
  if l.id is null or p_up is null then raise exception 'We can''t find that room.' using errcode = 'P0001', hint = 'takeover_gone'; end if;
  if not p_up then
    update public.listings set status = 'archived' where id = p_id and status in ('pending_approval', 'active', 'pending');
    return;
  end if;
  perform public.check_poster();
  select * into r from public.posting_problem('housing', l.campus_id, true);
  if r.hint is not null and r.hint <> 'need_hosts' then raise exception '%', r.message using errcode = 'P0001', hint = r.hint; end if;
  if l.status not in ('archived', 'rented', 'pending') or t.agreed_at is null or l.takeover_until <= public.lagos_today() then
    raise exception 'This room can''t go back up.' using errcode = 'P0001', hint = 'post_takeover';
  end if;
  if exists (select 1 from public.listings o where o.owner_id = l.owner_id and o.id <> p_id and o.takeover_until >= public.lagos_today() and o.status in ('active', 'pending', 'pending_approval')) then
    raise exception 'You already have a room up for someone to take over.' using errcode = 'P0001', hint = 'post_takeover_open';
  end if;
  update public.listings set status = 'active' where id = p_id;
end $$;

-- What the team reads in the queue. A host on Plaza gets 3 days to answer first.
create or replace function public.takeover_note(p_id uuid) returns text language sql stable security definer set search_path = '' as $$
  select 'ROOM TAKEOVER, rent paid until ' || to_char(l.takeover_until, 'FMDD Mon YYYY') || '. ' || case when t.agreed_by = 'host' then 'The host agreed on Plaza.'
    when t.landlord_user is not null then 'The host, ' || coalesce(h.full_name, 'unknown') || coalesce(' (' || h.phone_number || ')', '') || ', hasn''t answered on Plaza. Call and ask before you approve.'
    else 'Call the landlord first: ' || t.landlord_name || ', ' || coalesce(t.landlord_phone, 'no number') || '. Approve only if they agree.' end
  from public.room_takeovers t join public.listings l on l.id = t.listing_id left join public.profiles h on h.id = t.landlord_user where t.listing_id = p_id
$$;
create or replace function public.takeover_with_host(p_id uuid) returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.room_takeovers t where t.listing_id = p_id and t.landlord_user is not null and t.agreed_at is null and t.created_at > now() - interval '3 days')
$$;

-- ── 3. Friday Drop ───────────────────────────────────────────────────────────
-- Deals lined up during the week open together on Friday at 6pm and end on Sunday at 6pm. No timer needed: every answer is worked out from the clock.
create table if not exists public.friday_rule (
  campus_id text primary key references public.campuses (id) on delete cascade,
  is_on boolean not null default false,
  least int not null default 10 check (least between 1 and 200), -- with fewer deals it doesn't open
  updated_at timestamptz not null default now()
);
create table if not exists public.friday_deals (
  listing_id uuid not null references public.marketplace_listings (id) on delete cascade,
  drop_on date not null,
  seller_id uuid not null references public.profiles (id) on delete cascade,
  price int not null check (price > 0),
  was int not null,
  created_at timestamptz not null default now(),
  primary key (listing_id, drop_on)
);
create index if not exists friday_by_day on public.friday_deals (drop_on, seller_id);
alter table public.friday_rule enable row level security;
alter table public.friday_deals enable row level security;
revoke all on public.friday_rule, public.friday_deals from public, anon, authenticated;

create or replace function public.friday_now() returns timestamptz language sql stable set search_path = '' as $$ select now() $$;

-- day: this week's Friday. next_day: the one sellers can still line up for.
create or replace function public.friday_times(out at timestamptz, out day date, out opens timestamptz, out ends timestamptz, out started boolean, out next_day date, out next_opens timestamptz) language sql stable set search_path = '' as $$
  select n, w + 4, (w + 4 + time '18:00') at time zone 'Africa/Lagos', (w + 6 + time '18:00') at time zone 'Africa/Lagos', s, case when s then w + 11 else w + 4 end, (case when s then w + 11 else w + 4 end + time '18:00') at time zone 'Africa/Lagos'
    from (select public.friday_now() n) a, lateral (select date_trunc('week', (n at time zone 'Africa/Lagos') + interval '6 hours')::date w) b, lateral (select n >= (w + 4 + time '18:00') at time zone 'Africa/Lagos' s) c
$$;

-- How many deals count for a Friday. Once it has opened, the sold ones still do.
create or replace function public.friday_count(p_campus text, p_day date, out deals int, out sellers int) language sql stable security definer set search_path = '' as $$
  select count(*)::int, count(distinct d.seller_id)::int from public.friday_deals d join public.marketplace_listings m on m.id = d.listing_id and m.campus_id = p_campus join public.profiles p on p.id = d.seller_id
   where d.drop_on = p_day and not coalesce(p.is_suspended, false) and (m.status = 'active' and m.price > d.price or m.status = 'sold' and (select t.started and t.day = p_day from public.friday_times() t))
$$;

create or replace function public.friday_drop(p_campus text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare r public.friday_rule; t record; c record; n record; live boolean;
begin
  select * into r from public.friday_rule where campus_id = p_campus;
  if not coalesce(r.is_on, false) or p_campus not in (select public.visible_campuses('market')) then return jsonb_build_object('on', false); end if;
  select * into t from public.friday_times(); select * into c from public.friday_count(p_campus, t.day); select * into n from public.friday_count(p_campus, t.next_day);
  live := t.started and c.deals >= r.least;
  return jsonb_build_object('on', true, 'now', t.at, 'opens', t.next_opens, 'live', live, 'ends', case when live then t.ends end, 'least', r.least, 'waiting', n.deals, 'sellers', n.sellers, 'ready', n.deals >= r.least,
    'kinds', case when n.deals >= r.least then (select jsonb_agg(k) from (select m.category k from public.friday_deals d join public.marketplace_listings m on m.id = d.listing_id and m.campus_id = p_campus and m.status = 'active' where d.drop_on = t.next_day group by 1 order by count(*) desc, 1 limit 4) x) end,
    'deals', case when live then (select coalesce(jsonb_agg(to_jsonb(m) || jsonb_build_object('deal', d.price, 'was', least(d.was, m.price)) order by m.status = 'sold', 1 - d.price::numeric / least(d.was, m.price) desc, d.created_at), '[]')
      from public.friday_deals d join public.marketplace_listings m on m.id = d.listing_id and m.campus_id = p_campus join public.profiles p on p.id = d.seller_id
      where d.drop_on = t.day and not coalesce(p.is_suspended, false) and m.status in ('active', 'sold') and least(d.was, m.price) > d.price and (auth.uid() is null or public.block_problem(auth.uid(), d.seller_id) is null)) else '[]' end,
    'mine', coalesce((select jsonb_agg(jsonb_build_object('id', m.id, 'title', m.title, 'photo', m.photos[1], 'deal', d.price, 'was', m.price, 'ok', m.status = 'active' and m.price > d.price) order by d.created_at)
      from public.friday_deals d join public.marketplace_listings m on m.id = d.listing_id where d.drop_on = t.next_day and d.seller_id = auth.uid()), '[]'));
end $$;

create or replace function public.line_up(p_post uuid, p_price int) returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); m public.marketplace_listings; t record; r record;
begin
  if me is null then raise exception 'Sign in to join the Friday Drop.' using errcode = '42501', hint = 'sign_in'; end if;
  select * into m from public.marketplace_listings where id = p_post and seller_id = me and status = 'active';
  if m.id is null then raise exception 'Choose one of your own items that is up now.' using errcode = 'P0001', hint = 'drop_item'; end if;
  if not exists (select 1 from public.friday_rule f where f.campus_id = m.campus_id and f.is_on) then raise exception 'The Friday Drop isn''t on right now.' using errcode = 'P0001', hint = 'drop_off'; end if;
  select * into r from public.posting_problem('market', m.campus_id, true);
  if r.hint is not null then raise exception '%', r.message using errcode = 'P0001', hint = r.hint; end if;
  if exists (select 1 from public.profiles p where p.id = me and p.is_suspended) then raise exception 'Your account is suspended, so you can''t post.' using errcode = 'P0001', hint = 'post_suspended'; end if;
  if p_price is null or p_price < 1 or p_price > m.price * 0.9 then raise exception 'Take at least 10%% off. ₦% or less.', to_char(floor(m.price * 0.9), 'FM999,999,999') using errcode = 'P0001', hint = 'drop_price'; end if;
  select * into t from public.friday_times();
  perform pg_advisory_xact_lock(hashtext('friday' || me));
  if (select count(*) from public.friday_deals d where d.seller_id = me and d.drop_on = t.next_day and d.listing_id <> p_post) >= 5 then raise exception 'You can line up 5 things for one Friday.' using errcode = 'P0001', hint = 'drop_full'; end if;
  insert into public.friday_deals (listing_id, drop_on, seller_id, price, was) values (p_post, t.next_day, me, p_price, m.price) on conflict (listing_id, drop_on) do update set price = excluded.price, was = least(public.friday_deals.was, excluded.was);
end $$;
create or replace function public.leave_line(p_post uuid) returns void language sql security definer set search_path = '' as $$
  delete from public.friday_deals where listing_id = p_post and seller_id = auth.uid() and drop_on = (select next_day from public.friday_times())
$$;

-- The team's switch
create or replace function public.friday_admin(p_campus text default null) returns jsonb language plpgsql stable security definer set search_path = '' as $$
begin
  perform public.need_admin();
  return (select coalesce(jsonb_agg(jsonb_build_object('campus_id', c.id, 'is_on', coalesce(r.is_on, false), 'least', coalesce(r.least, 10), 'deals', n.deals, 'sellers', n.sellers, 'opens', t.next_opens) order by c.id), '[]')
    from public.campuses c cross join public.friday_times() t left join public.friday_rule r on r.campus_id = c.id cross join lateral public.friday_count(c.id, t.next_day) n where c.is_active and (p_campus is null or c.id = p_campus));
end $$;
create or replace function public.set_friday(p_on boolean, p_least int, p_campus text default null) returns void language plpgsql security definer set search_path = '' as $$
declare who text := public.need_admin(); c text;
begin
  if p_on is null or p_least is null or p_least not between 1 and 200 then raise exception 'Choose how many deals it needs, from 1 to 200.' using errcode = '22023'; end if;
  for c in select id from public.campuses where is_active and (p_campus is null or id = p_campus) loop
    insert into public.friday_rule (campus_id, is_on, least) values (c, p_on, p_least) on conflict (campus_id) do update set is_on = p_on, least = p_least, updated_at = now();
    insert into public.admin_audit_logs (admin_id, admin_name, action, target, category, campus_id, details) values (auth.uid(), who, 'Changed a section', 'Friday Drop', 'Content', c, case when p_on then 'on, opens with ' || p_least || ' deals or more' else 'off' end);
  end loop;
end $$;

-- ── A new campus starts with the same checks and prices as the ones we have ──
create or replace function public.add_campus_sections() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  insert into public.sections (campus_id, section, status, who_post, approval, fee) values
    (new.id, 'market', 'on', 'everyone', 'none', null), (new.id, 'housing', 'on', 'hosts', 'none', null), (new.id, 'roommates', 'on', 'everyone', 'none', null),
    (new.id, 'events', 'soon', 'verified', 'first', 1000), (new.id, 'services', 'soon', 'verified', 'every', 500), (new.id, 'food', 'soon', 'everyone', 'every', null), (new.id, 'study', 'soon', 'everyone', 'every', null)
  on conflict do nothing;
  return new;
end $$;

-- ── Reports, the team's pages and the nightly job ────────────────────────────
alter table public.reports drop constraint if exists reports_target_type_check;
alter table public.reports add constraint reports_target_type_check
  check (target_type in ('housing', 'market', 'roommates', 'events', 'services', 'food', 'study', 'wanted', 'moving', 'user', 'listing', 'message'));

do $$ declare f record; d text; begin
  for f in select * from (values
    ('public.reported_thing(text,uuid)', $a$when 'user' then select$a$,
      $b$when 'moving' then select 'Moving out sale', s.user_id, s.campus_id, s.status into title, owner_id, campus_id, status from public.moving_sales s where s.id = p_id;
    when 'user' then select$b$),
    ('public.decide_report(text,uuid,text,text)', $a$when 'food' then update$a$, $b$when 'moving' then perform public.moving_down(p_id, true);
      when 'food' then update$b$),
    ('console.take_down(text,uuid)', $a$when 'food' then update$a$, $b$when 'moving' then perform public.moving_down(p_id, true);
    when 'food' then update$b$),
    ('public.console_act(jsonb,text,text)', $a$when 'food' then update$a$, $b$when 'moving' then perform public.moving_down(x.id, false);
        when 'food' then update$b$),
    ('public.console_post(text,uuid)', $a$when 'food' then 'kitchen_chefs'$a$, $b$when 'moving' then 'moving_sales' when 'food' then 'kitchen_chefs'$b$),
    ('public.waiting_posts(text)', $a$l.photos[1] ph, l.description a,$a$, $b$l.photos[1] ph, concat_ws(' ', case when l.takeover_until is not null then public.takeover_note(l.id) end, l.description) a,$b$),
    ('public.waiting_posts(text)', $a$where x.st = 'pending_approval' and$a$, $b$where x.st = 'pending_approval' and not (x.s = 'housing' and public.takeover_with_host(x.i)) and$b$),
    ('public.plaza_nightly()', $a$perform public.prune_notifications();$a$, $b$update public.listings set status = 'archived' where takeover_until < public.lagos_today() and status in ('active', 'pending', 'pending_approval');
  delete from public.friday_deals where drop_on < public.lagos_today() - 60;
  perform public.prune_notifications();$b$)) v (fn, a, b)
  loop
    d := pg_get_functiondef(f.fn::regprocedure);
    if strpos(d, f.b) > 0 then continue; end if; -- a second run
    if (length(d) - length(replace(d, f.a, ''))) / length(f.a) <> 1 then raise exception '% isn''t what this file expects. Nothing was changed.', f.fn; end if;
    execute replace(d, f.a, f.b);
  end loop;
  d := rtrim(pg_get_viewdef('console.posts'::regclass), '; ');
  if strpos(d, 'moving_sales') = 0 then
    execute 'create or replace view console.posts as ' || d || $v$ union all select 'moving', s.id, 'Moving out sale', s.user_id, (select m.photos[1] from public.marketplace_listings m where m.sale_id = s.id order by m.price desc limit 1), s.all_price, s.campus_id, s.created_at, null::timestamptz,
      case when s.status = 'rejected' then 'down' when s.status = 'active' and s.pickup_day >= public.lagos_today() then 'live' else 'closed' end from public.moving_sales s$v$;
  end if;
end $$;

-- ── Who may call what ────────────────────────────────────────────────────────
do $$ declare f record; begin
  for f in select p.oid::regprocedure::text fn, case when p.proname in ('moving_out', 'moving_one', 'friday_drop', 'lagos_today') then 'anon, authenticated'
      when p.proname in ('my_moving', 'post_moving', 'open_moving', 'change_moving', 'end_moving', 'ask_for_all', 'lodges_here', 'post_takeover', 'takeover', 'answer_takeover', 'set_takeover', 'line_up', 'leave_line', 'friday_admin', 'set_friday') then 'authenticated' end who
    from pg_proc p where p.pronamespace = 'public'::regnamespace and p.proname in ('lagos_today', 'guard_sale_item', 'moving_json', 'moving_open', 'moving_out', 'moving_one', 'my_moving', 'check_moving', 'open_moving', 'post_moving', 'change_moving', 'end_moving', 'ask_for_all', 'moving_down',
      'guard_takeover', 'takeover_decided', 'is_host', 'lodges_here', 'post_takeover', 'takeover', 'answer_takeover', 'set_takeover', 'takeover_note', 'takeover_with_host', 'friday_now', 'friday_times', 'friday_count', 'friday_drop', 'line_up', 'leave_line', 'friday_admin', 'set_friday')
  loop
    execute 'revoke all on function ' || f.fn || ' from public, anon, authenticated';
    if f.who is not null then execute 'grant execute on function ' || f.fn || ' to ' || f.who; end if;
  end loop;
end $$;
notify pgrst, 'reload schema';
