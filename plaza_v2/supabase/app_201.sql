-- For Android 2.0.1: blocking, better alerts, deleting your account, crash reports, "Still available?".
-- Safe to run twice. Changes no rows by itself: nothing is asked, hidden or deleted until public.plaza_nightly() runs or someone uses the app.
-- Goes with two functions on the server: send-push (changed) and clean-files (new).

-- ── 1. Blocking ─────────────────────────────────────────────────────────────
create index if not exists blocked_users_blocked on public.blocked_users (blocked_id);

-- For the triggers below only. People can't call it, so nobody can look up who blocked whom.
create or replace function public.block_problem(me uuid, them uuid) returns text language sql stable security definer set search_path to '' as $$
  select case when b.blocker_id = me then 'You blocked this person. Unblock them first.' else 'You can''t contact this person.' end
  from public.blocked_users b where (b.blocker_id = me and b.blocked_id = them) or (b.blocker_id = them and b.blocked_id = me) order by b.blocker_id = me desc limit 1 $$;
revoke all on function public.block_problem(uuid, uuid) from public, anon, authenticated;

create or replace function public.guard_contact() returns trigger language plpgsql security definer set search_path to '' as $$
declare me uuid := auth.uid(); them uuid; why text;
begin
  if me is null then return new; end if; -- the server
  if tg_table_name = 'conversations' and tg_op = 'UPDATE' then
    if (new.participant_1, new.participant_2) is distinct from (old.participant_1, old.participant_2) then
      raise exception 'The people in a chat can''t be changed.' using errcode = '42501';
    end if;
    return new;
  end if;
  if not exists (select 1 from public.profiles where id = me) then -- a sign-in outlives a deleted account by up to an hour
    raise exception 'This account no longer exists.' using errcode = '42501';
  end if;
  if tg_table_name = 'messages' then
    select case when c.participant_1 = me then c.participant_2 else c.participant_1 end into them from public.conversations c where c.id = new.conversation_id;
  elsif tg_table_name = 'conversations' then
    them := case when new.participant_1 = me then new.participant_2 else new.participant_1 end;
  else
    them := new.receiver_id;
  end if;
  if not exists (select 1 from public.profiles where id = them) then
    raise exception 'This person is no longer on Plaza.' using errcode = 'P0001', hint = 'person_gone';
  end if;
  why := public.block_problem(me, them);
  if why is not null then raise exception '%', why using errcode = 'P0001', hint = 'blocked'; end if;
  return new;
end $$;
create or replace trigger guard_contact before insert on public.messages for each row execute function public.guard_contact();
create or replace trigger guard_contact before insert or update on public.conversations for each row execute function public.guard_contact();
create or replace trigger guard_contact before insert on public.roommate_handshakes for each row execute function public.guard_contact();

-- The same for posting
create or replace function public.check_poster(OUT full_name text, OUT avatar_url text, OUT is_verified boolean) language plpgsql set search_path to '' as $$
declare s record;
begin
  select * into s from public.my_posting_state();
  if s.is_suspended is null then
    raise exception 'This account no longer exists.' using errcode = '42501';
  elsif s.is_suspended then
    raise exception 'Your account is suspended, so you can''t post.' using errcode = 'P0001', hint = 'post_suspended';
  elsif s.posts_today >= 30 then
    raise exception 'You''ve reached today''s limit of 30 posts. Try again tomorrow.' using errcode = 'P0001', hint = 'post_limit';
  end if;
  full_name := s.full_name; avatar_url := s.avatar_url; is_verified := coalesce(s.is_verified, false);
end $$;

create or replace function public.block_person(p_person uuid, p_on boolean) returns void language plpgsql security definer set search_path to '' as $$
declare me uuid := auth.uid();
begin
  if me is null then raise exception 'Sign in first.' using errcode = '42501'; end if;
  if not p_on then delete from public.blocked_users where blocker_id = me and blocked_id = p_person; return; end if;
  if p_person = me then raise exception 'You can''t block yourself.' using errcode = 'P0001', hint = 'block_self'; end if;
  if not exists (select 1 from public.profiles where id = p_person) then raise exception 'This person is no longer on Plaza.' using errcode = 'P0001', hint = 'person_gone'; end if;
  insert into public.blocked_users (blocker_id, blocked_id) values (me, p_person) on conflict (blocker_id, blocked_id) do nothing;
  -- Roommate requests between them end, and with them the shared phone numbers
  delete from public.roommate_handshakes where (sender_id = me and receiver_id = p_person) or (sender_id = p_person and receiver_id = me);
end $$;
revoke all on function public.block_person(uuid, boolean) from public, anon; grant execute on function public.block_person(uuid, boolean) to authenticated;

create or replace function public.get_contact_phone(p_user uuid) returns text language plpgsql stable security definer set search_path to '' as $$
declare me uuid := auth.uid();
begin
  if me is null then return null; end if;
  if me = p_user or public.is_admin()
     or (public.block_problem(me, p_user) is null and (
       exists (select 1 from public.roommate_handshakes h where h.status = 'accepted' and ((h.sender_id = me and h.receiver_id = p_user) or (h.sender_id = p_user and h.receiver_id = me)))
       or exists (select 1 from public.conversations c where (c.participant_1 = me and c.participant_2 = p_user) or (c.participant_1 = p_user and c.participant_2 = me))))
  then return (select coalesce(nullif(phone_number, ''), phone) from public.profiles where id = p_user); end if;
  return null;
end $$;

-- ── 2. Alerts ───────────────────────────────────────────────────────────────
-- What an alert says. Offers, pictures and so on are kept as codes such as [OFFER:15000].
create or replace function public.chat_preview(t text) returns text language sql immutable set search_path to '' as $$
  select case
    when t like '[SAFETY\_FLAG] %' then substr(t, 15)
    when t like '[AUDIO:%' then 'Sent a voice note'
    when t like '[MEDIA:%' then 'Sent a picture'
    when t ~ '^\[OFFER:[₦, ]*\d[\d, ]{0,14}(\.0+)?\]$' then 'Offered ₦' || to_char(split_part(regexp_replace(t, '[^\d.]', '', 'g'), '.', 1)::bigint, 'FM999,999,999,999')
    when t like '[OFFER:%' then 'Made an offer'
    when t like '[MEETUP:%' then 'Suggested a place to meet'
    when t like '[INQUIRY:%' then 'Asked about a listing'
    else t end $$;

create or replace function public.trg_notify_message() returns trigger language plpgsql security definer set search_path to 'public' as $$
declare
  v_to uuid; v_name text; v_existing uuid;
  v_preview text := left(coalesce(nullif(public.chat_preview(new.content), ''), case when new.media_url is not null then 'Sent a picture' else '' end), 280);
begin
  select case when participant_1 = new.sender_id then participant_2 else participant_1 end into v_to from conversations where id = new.conversation_id;
  if v_to is null or v_to = new.sender_id then return new; end if;
  select coalesce(full_name, 'Someone') into v_name from profiles where id = new.sender_id;
  select id into v_existing from notifications
   where user_id = v_to and type = 'chat' and is_read = false and data->>'conversation_id' = new.conversation_id::text limit 1;
  if v_existing is not null then
    update notifications set title = left(v_name, 120), body = v_preview, created_at = now() where id = v_existing;
  else
    perform plaza_notify(v_to, 'chat', v_name, v_preview, jsonb_build_object('conversation_id', new.conversation_id, 'route', '/chats/' || new.conversation_id));
  end if;
  return new;
end $$;

-- A second message updates the unread alert, so that has to reach the phone too. Only the server can change created_at to now.
create or replace trigger push_again after update of created_at on public.notifications for each row
  when (new.type = 'chat' and not new.is_read and new.created_at > old.created_at and pg_trigger_depth() > 0) execute function public.trg_push_notification();

-- ── 3. Crash reports ────────────────────────────────────────────────────────
-- One row for each different fault. No account, phone number or message is kept.
create table if not exists public.app_faults (
  id text primary key, app text not null, platform text not null, screen text, error text not null, stack text,
  times int not null default 1, first_at timestamptz not null default now(), last_at timestamptz not null default now(), fixed_at timestamptz);
alter table public.app_faults enable row level security;
revoke all on public.app_faults from public, anon, authenticated;

create or replace function public.without_private(t text) returns text language sql immutable set search_path to '' as $$
  select regexp_replace(regexp_replace(regexp_replace(regexp_replace(t,
    '[\w.+-]+@[\w-]+(\.[\w-]+)+', '<email>', 'g'), 'eyJ[\w-]+\.[\w-]+(\.[\w-]*)?', '<key>', 'g'),
    '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}', '<id>', 'g'), '\+?\d[\d ]{8,}\d', '<number>', 'g') $$;

create or replace function public.report_fault(p_app text, p_platform text, p_screen text, p_error text, p_stack text) returns void language plpgsql security definer set search_path to '' as $$
declare e text := left(public.without_private(left(p_error, 2000)), 500); s text := left(public.without_private(left(p_stack, 8000)), 4000); k text;
begin
  if coalesce(btrim(e), '') = '' or coalesce(p_app, '') !~ '^[\w.+-]{1,30}$' or coalesce(p_platform, '') !~ '^[a-zA-Z]{1,20}$' then return; end if;
  k := md5(p_app || p_platform || regexp_replace(e, '\d+', '#', 'g') || coalesce((select string_agg(l, '|' order by n) from (select l, n from regexp_split_to_table(s, '\n') with ordinality x(l, n) limit 4) y), ''));
  update public.app_faults set times = least(times + 1, 1000000), last_at = now(), fixed_at = null where id = k;
  if found then return; end if;
  if (select count(*) from public.app_faults where first_at > now() - interval '1 hour') >= 60 then return; end if; -- a flood can't fill the disk
  insert into public.app_faults (id, app, platform, screen, error, stack) values (k, p_app, p_platform, left(regexp_replace(public.without_private(p_screen), '\?.*', ''), 120), e, s) on conflict (id) do nothing;
end $$;
revoke all on function public.report_fault(text, text, text, text, text) from public; grant execute on function public.report_fault(text, text, text, text, text) to anon, authenticated;

create or replace function public.console_faults() returns jsonb language plpgsql stable security definer set search_path to '' as $$
begin
  perform public.need_admin();
  return (select coalesce(jsonb_agg(to_jsonb(f) order by f.last_at desc), '[]') from (select * from public.app_faults where fixed_at is null order by last_at desc limit 50) f);
end $$;
create or replace function public.console_fault_fixed(p_id text) returns void language plpgsql security definer set search_path to '' as $$
begin perform public.need_admin(); update public.app_faults set fixed_at = now() where id = p_id; end $$; -- it comes back by itself if it happens again
revoke all on function public.console_faults(), public.console_fault_fixed(text) from public, anon; grant execute on function public.console_faults(), public.console_fault_fixed(text) to authenticated;

-- ── 4. "Still available?" ───────────────────────────────────────────────────
create table if not exists public.post_checks (
  section text not null check (section in ('market', 'housing', 'roommates')), post_id uuid not null, owner_id uuid not null references public.profiles (id) on delete cascade,
  confirmed_at timestamptz, asked_at timestamptz, hidden_at timestamptz, primary key (section, post_id));
create index if not exists post_checks_owner on public.post_checks (owner_id);
alter table public.post_checks enable row level security;
revoke all on public.post_checks from public, anon, authenticated;

create or replace view console.checkable with (security_invoker = true) as
  select 'market' section, id, seller_id owner_id, title, photos[1] photo, price::bigint price, status, created_at, greatest(featured_until, boost_expires_at) boosted from public.marketplace_listings
  union all select 'housing', id, owner_id, title, photos[1], rent_amount::bigint, status, created_at, greatest(featured_until, boost_expires_at) from public.listings
  union all select 'roommates', id, user_id, 'Your roommate post' || coalesce(', ' || nullif(preferred_location, ''), ''), photos[1], budget_max::bigint, status, created_at, featured_until from public.roommate_requests;
revoke all on console.checkable from public, anon, authenticated;

-- Any change by the owner while the post is up counts as "yes, still here".
create or replace function public.post_touched() returns trigger language plpgsql security definer set search_path to '' as $$
declare s text := tg_argv[0];
begin
  if tg_op = 'DELETE' then delete from public.post_checks where section = s and post_id = old.id; return null; end if;
  if new.status = 'active' and (old.status <> 'active' or auth.uid() = (to_jsonb(new) ->> tg_argv[1])::uuid) then
    insert into public.post_checks (section, post_id, owner_id, confirmed_at) values (s, new.id, (to_jsonb(new) ->> tg_argv[1])::uuid, now())
      on conflict (section, post_id) do update set confirmed_at = now(), asked_at = null, hidden_at = null;
  elsif new.status <> 'active' and old.status is distinct from new.status then
    delete from public.post_checks where section = s and post_id = new.id;
  end if;
  return null;
exception when foreign_key_violation then return null; -- a post whose owner is gone
end $$;
create or replace trigger post_touched after update or delete on public.marketplace_listings for each row execute function public.post_touched('market', 'seller_id');
create or replace trigger post_touched after update or delete on public.listings for each row execute function public.post_touched('housing', 'owner_id');
create or replace trigger post_touched after update or delete on public.roommate_requests for each row execute function public.post_touched('roommates', 'user_id');

-- Hiding starts off, because every post on Plaza was old when this was written. Admins switch it on under Controls.
create table if not exists public.post_check_rule (one boolean primary key default true check (one), hide_after int check (hide_after between 3 and 90));
insert into public.post_check_rule (hide_after) values (null) on conflict do nothing;
alter table public.post_check_rule enable row level security;
revoke all on public.post_check_rule from public, anon, authenticated;

create or replace function public.console_post_checks(p_hide_after int default -1) returns jsonb language plpgsql security definer set search_path to '' as $$
declare was int; who text;
begin
  perform public.need_admin();
  if p_hide_after is distinct from -1 then
    select hide_after into was from public.post_check_rule for update;
    update public.post_check_rule set hide_after = p_hide_after;
    if was is null and p_hide_after is not null then update public.post_checks set asked_at = now() where asked_at is not null and hidden_at is null; end if; -- everyone gets the full time
    select full_name into who from public.profiles where id = auth.uid();
    insert into public.admin_audit_logs (admin_id, admin_name, action, target, category) values (auth.uid(), coalesce(who, 'Admin'),
      case when p_hide_after is null then 'Stopped hiding posts nobody confirmed' else format('Set posts nobody confirms to hide after %s days', p_hide_after) end, 'Old posts', 'Content');
  end if;
  return jsonb_build_object('hide_after', (select hide_after from public.post_check_rule), 'waiting', (select count(*) from public.post_checks where asked_at is not null and hidden_at is null), 'hidden', (select count(*) from public.post_checks where hidden_at is not null),
    'old', (select count(*) from console.checkable p left join public.post_checks c on c.section = p.section and c.post_id = p.id where p.status = 'active' and greatest(p.created_at, c.confirmed_at) < now() - interval '30 days'));
end $$;
revoke all on function public.console_post_checks(int) from public, anon; grant execute on function public.console_post_checks(int) to authenticated;

-- Asks after 30 days, and hides what nobody answered for p_hide more. Without p_hide nothing is hidden.
drop function if exists public.check_old_posts(int, int);
create function public.check_old_posts(p_hide int, p_ask int default 30) returns jsonb language plpgsql security definer set search_path to '' as $$
declare r record; asked int := 0; hidden int := 0; late record;
begin
  create temp table if not exists _late (section text, id uuid, owner_id uuid) on commit drop;
  truncate _late;
  insert into _late select c.section, c.post_id, c.owner_id from public.post_checks c join console.checkable p on p.section = c.section and p.id = c.post_id
    where c.hidden_at is null and c.asked_at < now() - make_interval(days => p_hide) and p.status = 'active' and coalesce(p.boosted, '-infinity') < now();
  update public.marketplace_listings set status = 'archived' where id in (select id from _late where section = 'market');
  update public.listings set status = 'archived' where id in (select id from _late where section = 'housing');
  update public.roommate_requests set status = 'closed' where id in (select id from _late where section = 'roommates');
  insert into public.post_checks (section, post_id, owner_id, asked_at, hidden_at) select section, id, owner_id, now(), now() from _late
    on conflict (section, post_id) do update set hidden_at = now();
  for r in select owner_id, count(*)::int n from _late group by 1 loop
    hidden := hidden + r.n;
    perform public.plaza_notify(r.owner_id, 'post_check', case when r.n = 1 then 'We hid 1 of your posts' else format('We hid %s of your posts', r.n) end,
      'You didn''t say if it''s still available. One tap puts it back.', '{"route": "/still-available"}');
  end loop;

  delete from _late;
  insert into _late select p.section, p.id, p.owner_id from console.checkable p join public.profiles o on o.id = p.owner_id left join public.post_checks c on c.section = p.section and c.post_id = p.id
    where p.status = 'active' and c.asked_at is null and greatest(p.created_at, c.confirmed_at) < now() - make_interval(days => p_ask) and coalesce(p.boosted, '-infinity') < now();
  insert into public.post_checks (section, post_id, owner_id, asked_at) select section, id, owner_id, now() from _late
    on conflict (section, post_id) do update set asked_at = now();
  for r in select owner_id, count(*)::int n from _late group by 1 loop
    asked := asked + r.n;
    perform public.plaza_notify(r.owner_id, 'post_check', 'Still available?', case when r.n = 1 then 'One of your posts is over a month old.' else format('%s of your posts are over a month old.', r.n) end
      || case when p_hide is null then ' Tell us, so buyers don''t waste their time.' else format(' Tell us within %s days or we''ll hide %s.', p_hide, case when r.n = 1 then 'it' else 'them' end) end, '{"route": "/still-available"}');
  end loop;
  return jsonb_build_object('asked', asked, 'hidden', hidden);
end $$;
revoke all on function public.check_old_posts(int, int) from public, anon, authenticated;

drop function if exists public.my_post_checks();
create function public.my_post_checks() returns table (section text, id uuid, title text, photo text, price bigint, hides_at timestamptz, hidden_at timestamptz) language sql stable security definer set search_path to '' as $$
  select c.section, c.post_id, p.title, p.photo, p.price, c.asked_at + make_interval(days => (select hide_after from public.post_check_rule)), c.hidden_at from public.post_checks c join console.checkable p on p.section = c.section and p.id = c.post_id
  where c.owner_id = auth.uid() and c.asked_at is not null and (p.status = 'active' or c.hidden_at is not null) order by c.hidden_at nulls first, c.asked_at, p.title $$;
revoke all on function public.my_post_checks() from public, anon; grant execute on function public.my_post_checks() to authenticated;

-- Runs with the person's own rights, so the posting rules still decide whether something may go back up.
create or replace function public.answer_post_check(p_section text, p_id uuid, p_here boolean) returns void language plpgsql set search_path to '' as $$
declare me uuid := auth.uid(); n int;
begin
  if p_section = 'market' then update public.marketplace_listings set status = case when p_here then 'active' else 'sold' end where id = p_id and seller_id = me and status in ('active', 'archived');
  elsif p_section = 'housing' then update public.listings set status = case when p_here then 'active' else 'rented' end where id = p_id and owner_id = me and status in ('active', 'archived');
  elsif p_section = 'roommates' then
    update public.roommate_requests set status = case when p_here then 'active' else 'closed' end where id = p_id and user_id = me and status in ('active', 'closed');
    if not p_here then perform public.drop_post_check(p_section, p_id); end if; -- hidden and closed look the same here
  end if;
  get diagnostics n = row_count;
  if p_section <> 'roommates' and n = 0 then raise exception 'This post has changed. Refresh and try again.' using errcode = 'P0001', hint = 'post_gone'; end if;
end $$;
create or replace function public.drop_post_check(p_section text, p_id uuid) returns void language sql security definer set search_path to '' as $$
  delete from public.post_checks where section = p_section and post_id = p_id and owner_id = auth.uid() $$;
revoke all on function public.answer_post_check(text, uuid, boolean), public.drop_post_check(text, uuid) from public, anon;
grant execute on function public.answer_post_check(text, uuid, boolean), public.drop_post_check(text, uuid) to authenticated;

-- ── 5. Deleting your account ────────────────────────────────────────────────
-- Files can't be removed from inside the database, so they wait here for the clean-files function.
create table if not exists public.files_to_remove (id bigint generated always as identity primary key, bucket text not null, path text not null, added_at timestamptz not null default now(), tries int not null default 0, unique (bucket, path));
alter table public.files_to_remove enable row level security;
revoke all on public.files_to_remove from public, anon, authenticated;
grant select, update, delete on public.files_to_remove to service_role;

create or replace function public.ask_to_clean_files() returns void language plpgsql security definer set search_path to 'public', 'extensions' as $$
declare v_key text;
begin
  if not exists (select 1 from public.files_to_remove where tries < 10) then return; end if;
  select value into v_key from public.platform_secrets where key = 'service_role_key';
  if v_key is null then return; end if;
  perform net.http_post(url := 'https://api.plazapro.shop/functions/v1/clean-files', headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer ' || v_key), body := '{}'::jsonb);
exception when others then null; -- plaza_nightly() tries again
end $$;
revoke all on function public.ask_to_clean_files() from public, anon, authenticated;

-- Why this account can't be deleted yet, or null.
create or replace function public.delete_problem(OUT hint text, OUT message text) language plpgsql stable security definer set search_path to '' as $$
declare me uuid := auth.uid(); p record; e record;
begin
  select * into p from public.profiles where id = me;
  if p.id is null then hint := 'sign_in'; message := 'Sign in first.';
  elsif p.is_admin or p.role in ('moderator', 'admin', 'super_admin') then hint := 'delete_staff'; message := 'You''re on the Plaza team. Ask a super admin to remove you from the team first.';
  elsif p.is_suspended then hint := 'delete_suspended'; message := 'Your account is suspended. Write to compliance@plazapro.shop to have it deleted.';
  else
    select m.title into e from public.event_money(null) m where m.organizer_id = me and m.owed > 0 limit 1;
    if found then hint := 'delete_owed'; message := format('Plaza still owes you ticket money for “%s”. Get paid first, then delete your account.', e.title); return; end if;
    select x.title into e from public.campus_events x where x.organizer_id = me and x.event_date > now() - interval '12 hours'
      and exists (select 1 from public.event_tickets t where t.event_id = x.id and t.user_id <> me and coalesce(t.status, '') <> 'cancelled') limit 1;
    if found then hint := 'delete_event'; message := format('People have tickets for “%s”. You can delete your account after it’s over.', e.title); end if;
  end if;
end $$;
revoke all on function public.delete_problem() from public, anon; grant execute on function public.delete_problem() to authenticated;

create or replace function public.delete_my_account(p_word text) returns void language plpgsql security definer set search_path to '' as $$
declare me uuid := auth.uid(); why record; pics text[];
begin
  if upper(btrim(coalesce(p_word, ''))) <> 'DELETE' then raise exception 'Type DELETE to confirm.' using errcode = 'P0001', hint = 'delete_word'; end if;
  select * into why from public.delete_problem();
  if why.hint is not null then raise exception '%', why.message using errcode = 'P0001', hint = why.hint; end if;

  -- Files: everything this person uploaded, and the Cloudinary photos of their posts
  insert into public.files_to_remove (bucket, path) select o.bucket_id, o.name from storage.objects o
    where o.owner_id = me::text or o.owner = me or (o.bucket_id in ('verification-docs', 'marketplace-photos', 'listing-photos', 'chat-media') and split_part(o.name, '/', 1) = me::text) or (o.bucket_id = 'avatars' and o.name ~ ('^(avatars/)?' || me::text))
    on conflict do nothing;
  delete from public.files_to_remove f using public.academic_materials a where f.bucket not in ('avatars', 'verification-docs', 'chat-media') and a.uploader_id = me and a.file_url like '%' || f.path; -- papers stay for everyone
  select array_agg(distinct u) into pics from (
    select unnest(photos) u from public.marketplace_listings where seller_id = me union all select unnest(photos) from public.listings where owner_id = me union all select unnest(photos) from public.roommate_requests where user_id = me
    union all select unnest(portfolio_photos) from public.campus_services where provider_id = me union all select banner_url from public.campus_events where organizer_id = me
    union all select unnest(array[banner_url, logo_url]) from public.kitchen_chefs where user_id = me union all select i.photo_url from public.food_items i join public.kitchen_chefs k on k.id = i.kitchen_id where k.user_id = me) z
    where u ~ '^https://res\.cloudinary\.com/[\w-]+/image/upload/.*plaza/(marketplace|listings|roommates|events|services|food)/';

  -- Posts and private things. Rows about money (payments, fees, ticket sales, payouts) stay, as the law asks, without a name.
  delete from public.marketplace_listings where seller_id = me;
  delete from public.listings where owner_id = me;
  delete from public.roommate_handshakes where sender_id = me or receiver_id = me;
  delete from public.roommate_requests where user_id = me;
  delete from public.campus_services where provider_id = me;
  delete from public.kitchen_chefs where user_id = me;
  delete from public.campus_events e where e.organizer_id = me and not exists (select 1 from public.ticket_sales s where s.event_id = e.id);
  update public.campus_events set organizer_name = 'Former member', organizer_avatar = null, status = case when status = 'active' then 'ended' else status end where organizer_id = me;
  update public.academic_materials set uploader_name = 'Former member' where uploader_id = me;
  delete from public.reviews where reviewee_id = me;
  update public.reviews set comment = null where reviewer_id = me; -- the stars stay, so the other person's rating doesn't move
  delete from public.favorites where user_id = me; delete from public.collections where user_id = me; delete from public.notifications where user_id = me;
  delete from public.blocked_users where blocker_id = me or blocked_id = me;
  delete from public.funnel_events where user_id = me; delete from public.campus_requests where user_id = me;
  update public.transactions set buyer_name = null where buyer_id = me; update public.transactions set seller_name = null where seller_id = me;
  update public.event_tickets set user_name = 'Former member' where user_id = me;
  -- Chats: the other person keeps theirs. What this person sent loses its pictures and voice notes. A chat both have left goes.
  update public.messages set content = 'Removed', media_url = null where sender_id = me and (media_url is not null or content like '[AUDIO:%' or content like '[MEDIA:%');
  update public.conversations set last_message_text = 'Removed' where me in (participant_1, participant_2) and last_message_sender_id = me and (last_message_text like '[AUDIO:%' or last_message_text like '[MEDIA:%');
  delete from public.conversations c where me in (c.participant_1, c.participant_2) and not exists (select 1 from public.profiles p where p.id = case when c.participant_1 = me then c.participant_2 else c.participant_1 end);

  insert into public.files_to_remove (bucket, path) select 'cloudinary', u from unnest(coalesce(pics, '{}')) u
    where not exists (select 1 from public.marketplace_listings where u = any (photos)) and not exists (select 1 from public.listings where u = any (photos)) and not exists (select 1 from public.roommate_requests where u = any (photos))
      and not exists (select 1 from public.campus_services where u = any (portfolio_photos)) and not exists (select 1 from public.campus_events where banner_url = u)
    on conflict do nothing;

  delete from public.profiles where id = me; -- ID details, phones and bank details go with it
  delete from auth.users where id = me;      -- and every sign-in
  perform public.ask_to_clean_files();
end $$;
revoke all on function public.delete_my_account(text) from public, anon; grant execute on function public.delete_my_account(text) to authenticated;

-- ── 6. Once a night, from the server's own timer ────────────────────────────
create or replace function public.plaza_nightly() returns jsonb language plpgsql security definer set search_path to '' as $$
declare r jsonb;
begin
  r := public.check_old_posts((select hide_after from public.post_check_rule));
  perform public.prune_notifications();
  delete from public.app_faults where last_at < now() - interval '90 days';
  perform public.ask_to_clean_files();
  return r || jsonb_build_object('files_waiting', (select count(*) from public.files_to_remove));
end $$;
revoke all on function public.plaza_nightly() from public, anon, authenticated;
notify pgrst, 'reload schema';
