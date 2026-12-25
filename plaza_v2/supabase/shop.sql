-- WhatsApp and Plaza together (safe to run more than once). Run as supabase_admin, after stage2.sql.
--   1. A shop link people choose themselves: go.plazapro.shop/shop/<name>
--   2. "Buyers can WhatsApp me": off until its owner turns it on. Only signed-in people can open a number, one at a time
--   3. How many people opened it, for the seller

create table if not exists public.shops (
  user_id uuid primary key references public.profiles(id) on delete cascade,
  link text, -- the newest of their shop_links
  whatsapp text check (whatsapp ~ '^[1-9][0-9]{10,14}$'),
  whatsapp_on boolean not null default false,
  updated_at timestamptz not null default now(),
  check (whatsapp is not null or not whatsapp_on)
);
-- Every name someone ever used stays theirs: old links are in WhatsApp bios and groups, and must not lead to somebody else
create table if not exists public.shop_links (
  link text primary key check (link ~ '^[a-z0-9]+(-[a-z0-9]+)*$' and length(link) between 3 and 30),
  user_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now()
);
create index if not exists shop_links_user on public.shop_links (user_id);
-- Who opened whose WhatsApp: once a day for each post
create table if not exists public.whatsapp_opens (
  viewer_id uuid not null references public.profiles(id) on delete cascade,
  owner_id uuid not null references public.profiles(id) on delete cascade,
  post_id uuid not null default '00000000-0000-0000-0000-000000000000', -- zeros: from the profile
  day date not null default current_date,
  primary key (viewer_id, day, owner_id, post_id)
);
create index if not exists whatsapp_opens_owner on public.whatsapp_opens (owner_id, day);

-- Nobody reads these directly, the functions below decide who sees what
alter table public.shops enable row level security;
alter table public.shop_links enable row level security;
alter table public.whatsapp_opens enable row level security;
revoke all on public.shops, public.shop_links, public.whatsapp_opens from public, anon, authenticated;

-- For everyone: whose shop it is, and whether they take WhatsApp messages. Never the number. p: a shop name or a person's id
create or replace function public.shop(p text) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare who uuid; k text := lower(left(coalesce(p, ''), 60));
begin
  if k ~ '^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$' then who := k::uuid;
  else select user_id into who from public.shop_links where link = k; end if;
  return (select jsonb_build_object('id', f.id, 'link', s.link, 'whatsapp', coalesce(s.whatsapp_on, false))
    from public.profiles f left join public.shops s on s.user_id = f.id where f.id = who and not coalesce(f.is_suspended, false));
end $$;

-- For its owner
create or replace function public.my_shop() returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('link', s.link, 'whatsapp', s.whatsapp, 'on', coalesce(s.whatsapp_on, false),
    'opened', (select count(distinct viewer_id) from public.whatsapp_opens where owner_id = f.id and day > current_date - 7))
  from public.profiles f left join public.shops s on s.user_id = f.id where f.id = auth.uid() $$;

create or replace function public.set_shop_link(p_link text) returns text language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); k text := lower(trim(coalesce(p_link, ''))); theirs uuid;
begin
  if me is null then raise exception 'Sign in first.' using errcode = '42501'; end if;
  if k !~ '^[a-z0-9]+(-[a-z0-9]+)*$' or length(k) not between 3 and 30 then
    raise exception 'Use 3 to 30 letters, numbers or dashes.' using errcode = 'P0001', hint = 'link_shape';
  end if;
  -- Names that could pass for us
  if replace(k, '-', '') ~ '(plaza|admin|official|support|verified|paystack|whatsapp)' or k in ('shop', 'help', 'staff', 'team', 'security', 'payment', 'payments', 'fulafia', 'test', 'null') then
    raise exception 'That name is not available. Try another.' using errcode = 'P0001', hint = 'link_taken';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('shop_links:' || me, 0));
  select user_id into theirs from public.shop_links where link = k;
  if theirs is null then
    if (select count(*) from public.shop_links where user_id = me) >= 5 then
      raise exception 'You have changed your link too many times. Use one of your earlier names.' using errcode = 'P0001', hint = 'link_limit';
    end if;
    insert into public.shop_links (link, user_id) values (k, me) on conflict do nothing;
    select user_id into theirs from public.shop_links where link = k; -- someone may have been a moment faster
  end if;
  if theirs is distinct from me then raise exception 'That name is taken. Try another.' using errcode = 'P0001', hint = 'link_taken'; end if;
  insert into public.shops (user_id, link) values (me, k) on conflict (user_id) do update set link = excluded.link, updated_at = now();
  return k;
end $$;

create or replace function public.set_shop_whatsapp(p_number text, p_on boolean) returns void language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); n text := nullif(regexp_replace(coalesce(p_number, ''), '\D', '', 'g'), '');
begin
  if me is null then raise exception 'Sign in first.' using errcode = '42501'; end if;
  if (n is null and coalesce(p_on, false)) or n !~ '^[1-9][0-9]{10,14}$' then
    raise exception 'Enter a full phone number.' using errcode = 'P0001', hint = 'no_phone';
  end if;
  insert into public.shops (user_id, whatsapp, whatsapp_on) values (me, n, coalesce(p_on, false))
    on conflict (user_id) do update set whatsapp = excluded.whatsapp, whatsapp_on = excluded.whatsapp_on, updated_at = now();
end $$;

-- The number, for one signed-in person who wants to write to one seller. At most 30 different people a day, so nobody can collect them
create or replace function public.open_whatsapp(p_user uuid, p_post uuid default null) returns text language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); n text; why text;
begin
  if me is null then raise exception 'Sign in first.' using errcode = '42501'; end if;
  if exists (select 1 from public.profiles where id = me and is_suspended) then raise exception 'Your account is on hold.' using errcode = 'P0001', hint = 'suspended'; end if;
  why := public.block_problem(me, p_user);
  if why is not null then raise exception '%', why using errcode = 'P0001', hint = 'blocked'; end if;
  select s.whatsapp into n from public.shops s join public.profiles f on f.id = s.user_id where s.user_id = p_user and s.whatsapp_on and not coalesce(f.is_suspended, false);
  if n is null then raise exception 'They don''t take WhatsApp messages any more. Write to them here on Plaza.' using errcode = 'P0001', hint = 'whatsapp_off'; end if;
  if me = p_user then return n; end if;
  perform pg_advisory_xact_lock(hashtextextended('whatsapp_opens:' || me, 0));
  if not exists (select 1 from public.whatsapp_opens where viewer_id = me and owner_id = p_user and day = current_date)
     and (select count(distinct owner_id) from public.whatsapp_opens where viewer_id = me and day = current_date) >= 30 then
    raise exception 'That''s a lot of sellers for one day. Try again tomorrow, or write to them here on Plaza.' using errcode = 'P0001', hint = 'whatsapp_limit';
  end if;
  -- Only a post of theirs that is really there counts for that post
  if p_post is not null and not exists (select 1 from public.listings where id = p_post and owner_id = p_user) and not exists (select 1 from public.marketplace_listings where id = p_post and seller_id = p_user) then p_post := null; end if;
  insert into public.whatsapp_opens (viewer_id, owner_id, post_id) values (me, p_user, coalesce(p_post, '00000000-0000-0000-0000-000000000000')) on conflict do nothing;
  delete from public.whatsapp_opens where viewer_id = me and day < current_date - 90;
  return n;
end $$;

revoke all on function public.shop(text), public.my_shop(), public.set_shop_link(text), public.set_shop_whatsapp(text, boolean), public.open_whatsapp(uuid, uuid) from public, anon, authenticated;
grant execute on function public.shop(text) to anon, authenticated, service_role;
grant execute on function public.my_shop(), public.set_shop_link(text), public.set_shop_whatsapp(text, boolean), public.open_whatsapp(uuid, uuid) to authenticated;
notify pgrst, 'reload schema';
