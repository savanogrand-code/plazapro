-- Wanted posts and saved searches: say what you need, and hear about it when it's posted.
-- Needs chats.sql first (and stage2.sql, app_201.sql, reports.sql, admin_console.sql before it). Safe to run again.
--   bash apply_v2.sh come_back.sql

-- ── Wanted posts ─────────────────────────────────────────────────────────────
-- Free. 3 open at a time, 30 days each. Read and written only through the functions below.
create table if not exists public.wanted_posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  campus_id text not null references public.campuses (id),
  section text not null check (section in ('market', 'housing', 'services')),
  what text not null check (length(btrim(what)) between 3 and 80),
  location text check (length(location) <= 60),
  max_price int check (max_price between 1 and 100000000),
  description text check (length(description) <= 300),
  status text not null default 'active' check (status in ('active', 'closed', 'rejected')), -- rejected: the team took it down
  created_at timestamptz not null default now(),
  expires_at timestamptz not null default now() + interval '30 days'
);
create index if not exists wanted_open on public.wanted_posts (campus_id, created_at desc) where status = 'active';
create index if not exists wanted_mine on public.wanted_posts (user_id, created_at desc);

-- Who said "I have this", so nobody is asked twice by the same seller
create table if not exists public.wanted_answers (
  wanted_id uuid not null references public.wanted_posts (id) on delete cascade,
  user_id uuid not null references public.profiles (id) on delete cascade,
  post_id uuid not null,
  created_at timestamptz not null default now(),
  primary key (wanted_id, user_id)
);
create index if not exists wanted_answers_user on public.wanted_answers (user_id, created_at);

alter table public.wanted_posts enable row level security;
alter table public.wanted_answers enable row level security;
revoke all on public.wanted_posts, public.wanted_answers from public, anon, authenticated;

create or replace function public.wanted_json(w public.wanted_posts) returns jsonb language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', w.id, 'section', w.section, 'campus_id', w.campus_id, 'what', w.what, 'area', w.location, 'max_price', w.max_price, 'note', w.description, 'created_at', w.created_at, 'expires_at', w.expires_at,
    'state', case when w.status = 'rejected' then 'down' when w.status = 'closed' or w.expires_at < now() then 'closed' else 'live' end,
    'user_id', p.id, 'name', coalesce(p.full_name, 'Plaza member'), 'photo', p.avatar_url, 'verified', coalesce(p.is_verified, false),
    'answers', (select count(*) from public.wanted_answers a where a.wanted_id = w.id))
  from public.profiles p where p.id = w.user_id
$$;

-- Others may see it: open, in a section this person can see, by someone who is allowed here and with no block between them
create or replace function public.wanted_open(w public.wanted_posts) returns boolean language sql stable security definer set search_path = '' as $$
  select w.status = 'active' and w.expires_at > now() and w.campus_id in (select public.visible_campuses(w.section))
    and exists (select 1 from public.profiles p where p.id = w.user_id and not coalesce(p.is_suspended, false))
    and (auth.uid() is null or public.block_problem(auth.uid(), w.user_id) is null)
$$;

create or replace function public.wanted(p_campus text, p_section text default null, p_words text default '', p_from int default 0, p_limit int default 24) returns setof jsonb
language sql stable security definer set search_path = '' as $$
  select public.wanted_json(w) from public.wanted_posts w, lateral (select public.search_fit(public.search_words(p_words), w.what, w.description, w.location) f) s
   where w.campus_id = p_campus and w.status = 'active' and w.expires_at > now() and (p_section is null or w.section = p_section) and s.f > 0 and public.wanted_open(w)
   order by s.f desc, w.created_at desc, w.id offset greatest(p_from, 0) limit least(greatest(p_limit, 1), 50)
$$;

create or replace function public.wanted_one(p_id uuid) returns jsonb language sql stable security definer set search_path = '' as $$
  select public.wanted_json(w) || jsonb_build_object('answered', exists (select 1 from public.wanted_answers a where a.wanted_id = w.id and a.user_id = auth.uid()),
    'chat', (select c.id from public.conversations c where w.user_id <> auth.uid() and ((c.participant_1 = auth.uid() and c.participant_2 = w.user_id) or (c.participant_1 = w.user_id and c.participant_2 = auth.uid())) order by c.last_message_at desc nulls last limit 1))
    from public.wanted_posts w where w.id = p_id and (w.user_id = auth.uid() or public.wanted_open(w))
$$;

create or replace function public.my_wanted() returns setof jsonb language sql stable security definer set search_path = '' as $$
  select public.wanted_json(w) from public.wanted_posts w where w.user_id = auth.uid() order by w.status = 'active' and w.expires_at > now() desc, w.created_at desc limit 30
$$;

create or replace function public.post_wanted(p_section text, p_what text, p_area text default null, p_max int default null, p_note text default null) returns uuid
language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); campus text; new_id uuid; what text := regexp_replace(btrim(coalesce(p_what, '')), '\s+', ' ', 'g');
begin
  if me is null then raise exception 'Sign in to ask for something.' using errcode = '42501', hint = 'sign_in'; end if;
  perform public.check_poster(); -- not suspended
  if p_section is null or p_section not in ('market', 'housing', 'services') then raise exception 'Choose what you''re looking for.' using errcode = 'P0001', hint = 'post_section'; end if;
  if length(what) not between 3 and 80 then raise exception 'Say what you need in 3 to 80 letters.' using errcode = 'P0001', hint = 'post_what'; end if;
  if length(btrim(p_area)) > 60 then raise exception 'Keep the area under 60 letters.' using errcode = 'P0001', hint = 'post_area'; end if;
  if length(btrim(p_note)) > 300 then raise exception 'Keep the details under 300 letters.' using errcode = 'P0001', hint = 'post_note'; end if;
  if p_max is not null and p_max not between 1 and 100000000 then raise exception 'Check the price.' using errcode = 'P0001', hint = 'post_price'; end if;
  select coalesce(p.campus_id, 'fulafia') into campus from public.profiles p where p.id = me;
  if not exists (select 1 from public.campuses c where c.id = campus and c.is_active) then raise exception 'That campus is not open on Plaza yet.' using errcode = 'P0001', hint = 'campus_not_open'; end if;
  if campus not in (select public.visible_campuses(p_section)) then raise exception '% isn''t open on your campus right now.', public.section_name(p_section) using errcode = 'P0001', hint = 'section_off'; end if;
  if exists (select 1 from public.section_people s where s.user_id = me and s.section = p_section and s.access = 'block') then
    raise exception 'You can''t post here. Contact support if you think that''s wrong.' using errcode = 'P0001', hint = 'section_blocked';
  end if;
  perform pg_advisory_xact_lock(hashtext('wanted' || me));
  if (select count(*) from public.wanted_posts w where w.user_id = me and w.status = 'active' and w.expires_at > now()) >= 3 then
    raise exception 'You can ask for 3 things at a time. Close one first.' using errcode = 'P0001', hint = 'post_wanted_full';
  end if;
  if (select count(*) from public.wanted_posts w where w.user_id = me and w.created_at > now() - interval '1 day') >= 6 then
    raise exception 'You''ve asked for a lot today. Try again tomorrow.' using errcode = 'P0001', hint = 'post_limit';
  end if;
  insert into public.wanted_posts (user_id, campus_id, section, what, location, max_price, description)
    values (me, campus, p_section, what, nullif(btrim(p_area), ''), p_max, nullif(btrim(p_note), '')) returning id into new_id;
  return new_id;
end $$;

create or replace function public.close_wanted(p_id uuid) returns void language plpgsql security definer set search_path = '' as $$
begin
  update public.wanted_posts set status = 'closed' where id = p_id and user_id = auth.uid() and status = 'active';
end $$;

-- "I have this": opens the chat with the person who asked, about one of my own open posts, and says so there once.
create or replace function public.answer_wanted(p_id uuid, p_post uuid) returns uuid language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); w public.wanted_posts; t record; why text; chat uuid; kind text; title text; price int;
begin
  if me is null then raise exception 'Sign in to answer.' using errcode = '42501', hint = 'sign_in'; end if;
  perform public.check_poster();
  select * into w from public.wanted_posts where id = p_id;
  if w.id is null then raise exception 'This is no longer on Plaza.' using errcode = 'P0001', hint = 'wanted_gone'; end if;
  if w.user_id = me then raise exception 'This is your own post.' using errcode = 'P0001', hint = 'wanted_own'; end if;
  why := public.block_problem(me, w.user_id);
  if why is not null then raise exception '%', why using errcode = 'P0001', hint = 'blocked'; end if;
  if not public.wanted_open(w) then raise exception 'They''re not looking for this any more.' using errcode = 'P0001', hint = 'wanted_gone'; end if;
  select * into t from public.reported_thing(w.section, p_post); -- title, owner, campus and status of any post
  if t.owner_id is distinct from me or t.status is distinct from 'active' then raise exception 'Choose one of your own posts that is up now.' using errcode = 'P0001', hint = 'wanted_post'; end if;
  title := left(t.title, 120);
  price := case w.section when 'market' then (select m.price from public.marketplace_listings m where m.id = p_post) when 'housing' then (select l.rent_amount from public.listings l where l.id = p_post) else (select s.starting_price from public.campus_services s where s.id = p_post) end;
  kind := case w.section when 'market' then 'marketplace' else w.section end;

  perform pg_advisory_xact_lock(hashtext('answer' || me));
  if (select count(*) from public.wanted_answers a where a.user_id = me and a.created_at > now() - interval '1 day') >= 20 and not exists (select 1 from public.wanted_answers a where a.wanted_id = p_id and a.user_id = me) then
    raise exception 'You''ve answered a lot of people today. Try again tomorrow.' using errcode = 'P0001', hint = 'wanted_limit';
  end if;
  select c.id into chat from public.conversations c where (c.participant_1 = me and c.participant_2 = w.user_id) or (c.participant_1 = w.user_id and c.participant_2 = me)
    order by (c.listing_id = p_post::text) desc nulls last, c.last_message_at desc nulls last limit 1;
  if chat is null then
    insert into public.conversations (listing_id, listing_type, participant_1, participant_2) values (p_post::text, kind, least(me, w.user_id), greatest(me, w.user_id)) returning id into chat;
  else
    update public.conversations set listing_id = p_post::text, listing_type = kind where id = chat and listing_id is distinct from p_post::text;
  end if;
  if not exists (select 1 from public.wanted_answers a where a.wanted_id = p_id and a.user_id = me and a.post_id = p_post) then
    insert into public.messages (conversation_id, sender_id, content) values (chat, me, 'You asked for “' || w.what || '”. I have this: ' || title || coalesce(', ₦' || to_char(nullif(price, 0), 'FM999,999,999'), '') || '.');
    insert into public.wanted_answers (wanted_id, user_id, post_id) values (p_id, me, p_post) on conflict (wanted_id, user_id) do update set post_id = excluded.post_id, created_at = now();
  end if;
  return chat;
end $$;

-- ── Saved searches ───────────────────────────────────────────────────────────
create table if not exists public.saved_searches (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles (id) on delete cascade,
  campus_id text not null references public.campuses (id),
  section text not null check (section in ('market', 'housing', 'services')),
  words text not null default '' check (length(words) <= 100),
  area text not null default '' check (length(area) <= 60),
  category text check (length(category) <= 40),
  condition text check (length(condition) <= 40),
  min_price int check (min_price >= 0),
  max_price int check (max_price >= 0),
  created_at timestamptz not null default now(),
  alerted_at timestamptz,         -- one alert a day
  last_post uuid,                 -- a post that goes down and up again isn't news
  fresh int not null default 0,   -- how many came since they last looked
  word_list text[] generated always as (public.search_words(words)) stored,
  area_list text[] generated always as (public.search_words(area)) stored
);
create index if not exists saved_searches_where on public.saved_searches (campus_id, section);
create index if not exists saved_searches_mine on public.saved_searches (user_id, created_at desc);
alter table public.saved_searches enable row level security;
revoke all on public.saved_searches from public, anon, authenticated;
grant select, delete, update (fresh) on public.saved_searches to authenticated;
drop policy if exists "Own searches" on public.saved_searches;
create policy "Own searches" on public.saved_searches for all to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

create or replace function public.save_search(p_campus text, p_section text, p_words text default '', p_area text default '', p_category text default null, p_condition text default null, p_min int default null, p_max int default null) returns uuid
language plpgsql security definer set search_path = '' as $$
declare me uuid := auth.uid(); s public.saved_searches; w text := lower(regexp_replace(btrim(coalesce(p_words, '')), '\s+', ' ', 'g')); a text := btrim(coalesce(p_area, ''));
begin
  if me is null or not exists (select 1 from public.profiles where id = me) then raise exception 'Sign in to get alerts.' using errcode = '42501', hint = 'sign_in'; end if;
  if p_section is null or p_section not in ('market', 'housing', 'services') or p_campus not in (select public.visible_campuses(p_section)) then raise exception 'That isn''t open here right now.' using errcode = 'P0001', hint = 'search_section'; end if;
  if length(w) > 100 or length(a) > 60 then raise exception 'That search is too long. Use fewer words.' using errcode = 'P0001', hint = 'search_long'; end if;
  if cardinality(public.search_words(w)) = 0 and cardinality(public.search_words(a)) = 0 and p_category is null and p_condition is null and p_min is null and p_max is null then
    raise exception 'Search for something first.' using errcode = 'P0001', hint = 'search_empty';
  end if;
  perform pg_advisory_xact_lock(hashtext('search' || me));
  select * into s from public.saved_searches x where x.user_id = me and x.campus_id = p_campus and x.section = p_section and x.words = w and lower(x.area) = lower(a)
    and (x.category, x.condition, x.min_price, x.max_price) is not distinct from (p_category, p_condition, p_min, p_max);
  if s.id is not null then return s.id; end if;
  if (select count(*) from public.saved_searches x where x.user_id = me) >= 10 then raise exception 'You can keep 10 alerts. Remove one first.' using errcode = 'P0001', hint = 'search_full'; end if;
  insert into public.saved_searches (user_id, campus_id, section, words, area, category, condition, min_price, max_price) values (me, p_campus, p_section, w, a, p_category, p_condition, p_min, p_max) returning * into s;
  return s.id;
end $$;

-- Tells the people whose search fits a new post. Matches the way market_search, housing_search and service_search do.
create or replace function public.tell_searchers() returns trigger language plpgsql security definer set search_path = '' as $$
declare r jsonb := to_jsonb(new); sec text := tg_argv[0]; owner uuid; v_name text; v_about text; v_place text; v_area text; cost int; kinds text[]; hits text[]; near text[]; one record;
begin
  if tg_op = 'UPDATE' and old.status = 'active' then return null; end if;
  owner := coalesce(r ->> 'owner_id', r ->> 'seller_id', r ->> 'provider_id')::uuid;
  if exists (select 1 from public.profiles p where p.id = owner and p.is_suspended) then return null; end if;
  if sec = 'market' then
    v_name := r ->> 'title'; v_about := concat_ws(' ', r ->> 'category', r ->> 'description'); v_place := r ->> 'location_text'; v_area := v_place; cost := (r ->> 'price')::numeric;
  elsif sec = 'housing' then
    v_name := concat_ws(' ', r ->> 'title', r ->> 'lodge_name'); cost := (r ->> 'rent_amount')::numeric;
    v_about := concat_ws(' ', r ->> 'category', r ->> 'room_type', r ->> 'description', (select string_agg(x, ' ') from jsonb_array_elements_text(case when jsonb_typeof(r -> 'amenities') = 'array' then r -> 'amenities' else '[]' end) x));
    v_place := concat_ws(' ', r ->> 'address', r ->> 'location'); v_area := concat_ws(' ', v_place, r ->> 'lodge_name');
  else
    v_name := r ->> 'title'; v_about := concat_ws(' ', r ->> 'category', r ->> 'description', r ->> 'provider_name'); v_place := r ->> 'location'; v_area := v_place; cost := (r ->> 'starting_price')::numeric;
  end if;
  kinds := case r ->> 'category' when 'flat' then '{flat,apartment}' when 'laptops' then '{laptops,electronics}' when 'phones' then '{phones,electronics}' when 'home_appliances' then '{home_appliances,appliances}' else array[r ->> 'category'] end;

  -- Thousands of searches share a few hundred words, so each word is looked up once
  select array_agg(w) into hits from (select distinct unnest(s.word_list) w from public.saved_searches s where s.campus_id = r ->> 'campus_id' and s.section = sec) x where public.search_fit(array[w], v_name, v_about, v_place) > 0;
  select array_agg(w) into near from (select distinct unnest(s.area_list) w from public.saved_searches s where s.campus_id = r ->> 'campus_id' and s.section = sec) x where public.search_fit(array[w], v_area, '', '') > 0;

  for one in
    with fits as (
      update public.saved_searches s set fresh = s.fresh + 1, last_post = new.id
       where s.campus_id = r ->> 'campus_id' and s.section = sec and s.user_id <> owner and s.last_post is distinct from new.id
         and (s.min_price is null or cost >= s.min_price) and (s.max_price is null or cost <= s.max_price)
         and (s.category is null or s.category = any (kinds)) and (s.condition is null or s.condition = r ->> 'condition')
         and s.word_list <@ coalesce(hits, '{}') and s.area_list <@ coalesce(near, '{}')
         and public.block_problem(s.user_id, owner) is null
         and exists (select 1 from public.profiles p where p.id = s.user_id and not coalesce(p.is_suspended, false))
         and exists (select 1 from public.sections x where x.campus_id = s.campus_id and x.section = sec and x.status <> 'off' and ((x.status = 'on' and public.in_section_group(x.who_see, s.user_id))
           or exists (select 1 from public.section_people y where y.user_id = s.user_id and y.section = sec and y.access = 'allow')))
      returning s.id, s.user_id, s.words, s.area, s.fresh, s.alerted_at)
    select distinct on (f.user_id) f.* from fits f where f.alerted_at is null or f.alerted_at < now() - interval '1 day' order by f.user_id, f.fresh desc
  loop
    perform public.plaza_notify(one.user_id, 'search', case when one.fresh > 1 then one.fresh || ' new posts match your alert' else 'Just posted: ' || (r ->> 'title') end,
      concat_ws('. ', case when one.fresh > 1 then 'The latest is ' || (r ->> 'title') end, case when cost > 0 then '₦' || to_char(cost, 'FM999,999,999') end, nullif(btrim(coalesce(r ->> 'location_text', r ->> 'location', r ->> 'address')), '')),
      jsonb_build_object('route', case when one.fresh > 1 then '/alerts/' || one.id else '/' || sec || '/' || new.id end));
    update public.saved_searches set alerted_at = now() where id = one.id;
  end loop;
  return null;
exception when others then -- an alert must never stop someone from posting
  raise warning 'tell_searchers: %', sqlerrm;
  return null;
end $$;

do $$ declare t text[]; begin
  foreach t slice 1 in array array[['marketplace_listings', 'market'], ['listings', 'housing'], ['campus_services', 'services']] loop
    execute format('drop trigger if exists tell_searchers on public.%I', t[1]);
    execute format('create trigger tell_searchers after insert or update of status on public.%I for each row when (new.status = ''active'') execute function public.tell_searchers(%L)', t[1], t[2]);
  end loop;
end $$;

-- ── Reports, the team's pages and the nightly job learn about wanted posts ───
alter table public.reports drop constraint if exists reports_target_type_check;
alter table public.reports add constraint reports_target_type_check
  check (target_type in ('housing', 'market', 'roommates', 'events', 'services', 'food', 'study', 'wanted', 'user', 'listing', 'message'));

-- Each function gets one line more. The rest of it stays exactly as it is on the server.
do $$ declare f record; d text; begin
  for f in select * from (values
    ('public.reported_thing(text,uuid)', $a$when 'user' then select$a$,
      $b$when 'wanted' then select 'Wanted: ' || w.what, w.user_id, w.campus_id, w.status into title, owner_id, campus_id, status from public.wanted_posts w where w.id = p_id;
    when 'user' then select$b$),
    ('public.decide_report(text,uuid,text,text)', $a$when 'food' then update$a$, $b$when 'wanted' then update public.wanted_posts set status = 'rejected' where id = p_id;
      when 'food' then update$b$),
    ('console.take_down(text,uuid)', $a$when 'food' then update$a$, $b$when 'wanted' then update public.wanted_posts set status = 'rejected' where id = p_id;
    when 'food' then update$b$),
    ('public.console_act(jsonb,text,text)', $a$when 'food' then update$a$, $b$when 'wanted' then update public.wanted_posts set status = 'active' where id = x.id;
        when 'food' then update$b$),
    ('public.console_post(text,uuid)', $a$when 'food' then 'kitchen_chefs'$a$, $b$when 'wanted' then 'wanted_posts' when 'food' then 'kitchen_chefs'$b$),
    ('public.plaza_nightly()', $a$perform public.prune_notifications();$a$, $b$update public.wanted_posts set status = 'closed' where status = 'active' and expires_at < now();
  perform public.prune_notifications();$b$)) v (fn, a, b)
  loop
    d := pg_get_functiondef(f.fn::regprocedure);
    if strpos(d, 'wanted') > 0 then continue; end if; -- a second run
    if (length(d) - length(replace(d, f.a, ''))) / length(f.a) <> 1 then raise exception '% isn''t what this file expects. Nothing was changed.', f.fn; end if;
    execute replace(d, f.a, f.b);
  end loop;
  d := rtrim(pg_get_viewdef('console.posts'::regclass), '; ');
  if strpos(d, 'wanted_posts') = 0 then
    execute 'create or replace view console.posts as ' || d || $v$ union all select 'wanted', id, what, user_id, null::text, max_price, campus_id, created_at, null::timestamptz,
      case when status = 'rejected' then 'down' when status = 'active' and expires_at > now() then 'live' else 'closed' end from public.wanted_posts$v$;
  end if;
end $$;

-- ── Who may call what ────────────────────────────────────────────────────────
revoke all on function public.wanted_json(public.wanted_posts), public.wanted_open(public.wanted_posts), public.tell_searchers(), public.wanted(text, text, text, int, int), public.wanted_one(uuid), public.my_wanted(),
  public.post_wanted(text, text, text, int, text), public.close_wanted(uuid), public.answer_wanted(uuid, uuid), public.save_search(text, text, text, text, text, text, int, int) from public, anon, authenticated;
grant execute on function public.wanted(text, text, text, int, int), public.wanted_one(uuid) to anon, authenticated;
grant execute on function public.my_wanted(), public.post_wanted(text, text, text, int, text), public.close_wanted(uuid), public.answer_wanted(uuid, uuid), public.save_search(text, text, text, text, text, text, int, int) to authenticated;
notify pgrst, 'reload schema';
