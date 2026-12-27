-- Chats and post videos for the team (safe to run more than once). Run as supabase_admin, after shop.sql.
--   1. A message can answer another one in the same chat.
--   2. How many messages wait in each of your chats.
--   3. The admin post page also gets the video.
-- No message, post or rule that exists is changed. Older apps keep working.

-- ── 1. Replies ──────────────────────────────────────────
alter table public.messages add column if not exists reply_to uuid references public.messages(id) on delete set null;
create index if not exists messages_reply_to on public.messages (reply_to) where reply_to is not null;

create or replace function public.guard_reply() returns trigger language plpgsql security definer set search_path = '' as $$
begin
  if not exists (select 1 from public.messages where id = new.reply_to and conversation_id = new.conversation_id) then
    new.reply_to := null; -- the message was removed meanwhile, or belongs to another chat: the words still go
  end if;
  return new;
end $$;
create or replace trigger guard_reply before insert on public.messages for each row when (new.reply_to is not null) execute function public.guard_reply();

-- ── 2. Unread ───────────────────────────────────────────
create index if not exists messages_unread on public.messages (conversation_id) where not is_read;

-- {"<chat>": 3, …}, only chats with something waiting
create or replace function public.my_unread() returns jsonb language sql stable security definer set search_path = '' as $$
  select coalesce(jsonb_object_agg(x.conversation_id, x.n), '{}') from (
    select m.conversation_id, count(*) n from public.conversations c join public.messages m on m.conversation_id = c.id
     where auth.uid() in (c.participant_1, c.participant_2) and not m.is_read and m.sender_id <> auth.uid()
     group by 1) x
$$;

-- ── 3. Videos for the team ──────────────────────────────
create or replace function public.console_post(p_kind text, p_id uuid) returns jsonb language plpgsql stable security definer set search_path = '' as $$
declare x console.posts; body jsonb; t text := case p_kind when 'housing' then 'listings' when 'market' then 'marketplace_listings' when 'roommates' then 'roommate_requests' when 'events' then 'campus_events'
  when 'services' then 'campus_services' when 'food' then 'kitchen_chefs' when 'study' then 'academic_materials' end;
begin
  perform public.need_staff();
  select * into x from console.posts p where p.kind = p_kind and p.id = p_id;
  if x.id is null then return null; end if;
  execute format('select to_jsonb(r) from public.%I r where id = $1', t) into body using p_id;
  return to_jsonb(x) || jsonb_build_object('person', console.brief(x.owner_id), 'about', coalesce(body ->> 'description', body ->> 'bio_note', body ->> 'bio'),
    'photos', case when jsonb_typeof(body -> 'photos') = 'array' then body -> 'photos' when jsonb_typeof(body -> 'portfolio_photos') = 'array' then body -> 'portfolio_photos' when x.photo is not null then jsonb_build_array(x.photo) else '[]' end,
    'facts', jsonb_strip_nulls(jsonb_build_object('Category', body ->> 'category', 'Condition', body ->> 'condition', 'Where', coalesce(nullif(body ->> 'address', ''), body ->> 'location_text', body ->> 'venue', body ->> 'preferred_location', body ->> 'lodge_name', body ->> 'location'),
      'When', body ->> 'event_date', 'Going', body ->> 'attendees_count', 'Session', body ->> 'session_year', 'Type', replace(body ->> 'material_type', '_', ' '), 'Level', body ->> 'level')),
    'file_url', body ->> 'file_url', 'video', body ->> 'video_url', 'dishes', case when p_kind = 'food' then (select coalesce(jsonb_agg(jsonb_build_object('name', f.name, 'price', f.price) order by f.name), '[]') from public.food_items f where f.kitchen_id::text = p_id::text) end,
    'report_list', (select coalesce(jsonb_agg(jsonb_build_object('reason', r.reason, 'details', r.description, 'status', r.status, 'at', r.created_at) order by r.created_at desc), '[]') from public.reports r where r.target_id = p_id),
    'log', (select coalesce(jsonb_agg(jsonb_build_object('by', l.admin_name, 'action', l.action, 'details', l.details, 'at', l.created_at) order by l.created_at desc), '[]') from public.admin_audit_logs l where l.target_id = p_id));
end $$;

revoke all on function public.guard_reply(), public.my_unread() from public, anon, authenticated;
grant execute on function public.my_unread() to authenticated;
notify pgrst, 'reload schema';
