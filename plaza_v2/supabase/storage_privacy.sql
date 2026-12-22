-- Private chat files and ID uploads (safe to run more than once). Run as supabase_admin.
--   1. A chat file can be opened only by the person who sent it and the people in that chat.
--      Before, any signed-in user could open all of them.
--   2. ID documents can be uploaded only to the person's own folder.
--   3. People can mark messages as read but no longer rewrite them. Before, either person in a chat could
--      change the other's messages, or make their own look like the other's, which would also defeat rule 1.
-- Files, messages and buckets are not changed. No app version edits anything but is_read.

create or replace function public.in_conversation(p_conversation text)
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.conversations c
                  where c.id::text = p_conversation and auth.uid() in (c.participant_1, c.participant_2));
$$;

-- Two kinds of path:
--   <conversation id>/<file>    new uploads
--   audio_<time>.m4a or .webm   voice notes from older apps, which don't say which chat they belong to.
--                               They open for whoever is in a chat where THE FILE'S OWNER sent them. Any other
--                               sender doesn't count, or people could name a stranger's file and open it.
create or replace function public.can_read_chat_file(p_name text, p_owner text)
returns boolean language sql stable security definer set search_path = '' as $$
  select auth.uid() is not null and (
    p_owner = auth.uid()::text
    or (strpos(p_name, '/') > 0 and public.in_conversation(split_part(p_name, '/', 1)))
    or (strpos(p_name, '/') = 0 and exists (
          select 1 from public.messages m
            join public.conversations c on c.id = m.conversation_id
           where auth.uid() in (c.participant_1, c.participant_2)
             and m.sender_id::text = p_owner
             and (strpos(m.content, '/chat-media/' || p_name) > 0 or strpos(m.media_url, '/chat-media/' || p_name) > 0))));
$$;

revoke all on function public.in_conversation(text), public.can_read_chat_file(text, text) from public, anon;
grant execute on function public.in_conversation(text), public.can_read_chat_file(text, text) to authenticated;

-- Policies add up, so every open one has to go
drop policy if exists "Chat participants can access media" on storage.objects;
drop policy if exists "Authenticated users read chat media" on storage.objects;
drop policy if exists "Chat participants can upload media" on storage.objects;
drop policy if exists "Authenticated users upload chat media" on storage.objects;
drop policy if exists "Users can upload own verification docs" on storage.objects;

drop policy if exists "Chat files: people in the chat read" on storage.objects;
create policy "Chat files: people in the chat read" on storage.objects for select to authenticated
  using (bucket_id = 'chat-media' and public.can_read_chat_file(name, coalesce(owner_id, owner::text)));

drop policy if exists "Chat files: people in the chat upload" on storage.objects;
create policy "Chat files: people in the chat upload" on storage.objects for insert to authenticated
  with check (bucket_id = 'chat-media'
              and (public.in_conversation(split_part(name, '/', 1)) or name ~ '^audio_[0-9]{10,17}\.(m4a|webm)$'));

revoke update on public.messages from public, anon, authenticated;
grant update (is_read) on public.messages to authenticated;

-- Stop, and undo everything above, if an open rule is left that this file doesn't know about
do $$
declare v text;
begin
  select string_agg(policyname, ', ') into v from pg_policies
   where schemaname = 'storage' and tablename = 'objects'
     and policyname not in ('Chat files: people in the chat read', 'Chat files: people in the chat upload',
                            'Users upload own KYC documents', 'Users view own KYC documents', 'Users and admins can view verification docs')
     and (coalesce(qual, '') || coalesce(with_check, '') ~ 'chat-media|verification-docs'
          or coalesce(qual, '') || coalesce(with_check, '') !~ 'bucket_id');
  if v is not null then raise exception 'Unexpected storage policies, nothing was changed: %', v; end if;
  if not exists (select 1 from pg_policies where schemaname = 'storage' and policyname = 'Users upload own KYC documents') then
    raise exception 'The own-folder rule for ID uploads is missing, nothing was changed';
  end if;
end $$;
