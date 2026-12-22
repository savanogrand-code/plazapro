create schema storage;
create table storage.objects (id uuid default gen_random_uuid(), bucket_id text, name text, owner uuid default auth.uid(), owner_id text default auth.uid()::text);
create function storage.foldername(name text) returns text[] language sql as $$ select (string_to_array(name, '/'))[1:array_length(string_to_array(name, '/'), 1) - 1] $$;
alter table storage.objects enable row level security;
grant usage on schema storage to anon, authenticated; grant select, insert, update on storage.objects to anon, authenticated;
create policy "Chat participants can access media" on storage.objects for select to authenticated using (bucket_id = 'chat-media');
create policy "Chat participants can upload media" on storage.objects for insert to authenticated with check (bucket_id = 'chat-media');
create policy "Authenticated users upload chat media" on storage.objects for insert with check (bucket_id = 'chat-media' and auth.uid() is not null);
create policy "Authenticated users read chat media" on storage.objects for select using (bucket_id = 'chat-media' and auth.uid() is not null);
create policy "Users can upload own verification docs" on storage.objects for insert with check (bucket_id = 'verification-docs' and auth.uid() is not null);
create policy "Users upload own KYC documents" on storage.objects for insert with check (bucket_id = 'verification-docs' and auth.uid()::text = (storage.foldername(name))[1]);
create policy "Users view own KYC documents" on storage.objects for select using (bucket_id = 'verification-docs' and (auth.uid()::text = (storage.foldername(name))[1] or public.is_admin()));
grant update on public.messages to anon, authenticated;
drop policy if exists "t update" on public.messages;
create policy "t update" on public.messages for update using (exists (select 1 from conversations c where c.id = conversation_id and auth.uid() in (c.participant_1, c.participant_2)));
create policy "t send" on public.messages for insert with check (auth.uid() = sender_id);
create policy "t conversations" on public.conversations for select using (auth.uid() in (participant_1, participant_2));
create policy "t read" on public.messages for select using (true);

-- A and B chat; C chats with A; D is in no chat
insert into auth.users (id, email) values ('f0000000-0000-0000-0000-00000000000a','fa@x.co'),('f0000000-0000-0000-0000-00000000000b','fb@x.co'),
  ('f0000000-0000-0000-0000-00000000000c','fc@x.co'),('f0000000-0000-0000-0000-00000000000d','fd@x.co');
insert into public.conversations (id, participant_1, participant_2) values
  ('fc000000-0000-0000-0000-0000000000ab','f0000000-0000-0000-0000-00000000000a','f0000000-0000-0000-0000-00000000000b'),
  ('fc000000-0000-0000-0000-0000000000ac','f0000000-0000-0000-0000-00000000000a','f0000000-0000-0000-0000-00000000000c');
insert into storage.objects (bucket_id, name, owner, owner_id) values
  ('chat-media','audio_1786106940808.m4a','f0000000-0000-0000-0000-00000000000a','f0000000-0000-0000-0000-00000000000a'),
  ('chat-media','audio_1786106940999.m4a','f0000000-0000-0000-0000-00000000000a',null),
  ('chat-media','fc000000-0000-0000-0000-0000000000ab/audio_1.m4a','f0000000-0000-0000-0000-00000000000b','f0000000-0000-0000-0000-00000000000b');
insert into public.messages (id, conversation_id, sender_id, content) values ('fd000000-0000-0000-0000-000000000001','fc000000-0000-0000-0000-0000000000ab','f0000000-0000-0000-0000-00000000000a',
  '[AUDIO:https://old.example/storage/v1/object/public/chat-media/audio_1786106940808.m4a]');

create function pg_temp.as_user(p text) returns void language sql as $$ select set_config('request.jwt.claim.sub', 'f0000000-0000-0000-0000-00000000000' || p, false) $$;
create function pg_temp.files(p text) returns text language plpgsql as $$ declare r text; begin
  perform pg_temp.as_user(p); set local role authenticated;
  select coalesce(string_agg(right(name, 11), ',' order by name), 'none') into r from storage.objects where bucket_id = 'chat-media'; reset role; return r; end $$;
create function pg_temp.try(p text, q text) returns text language plpgsql as $$ declare n int; begin
  perform pg_temp.as_user(p); set local role authenticated;
  execute q; get diagnostics n = row_count; reset role; return n::text;
  exception when insufficient_privilege then reset role; return 'refused'; end $$;
create function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got = want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;

select pg_temp.ok('before: a stranger sees every chat file', pg_temp.files('d'), '6940808.m4a,6940999.m4a,audio_1.m4a');
\i storage_privacy.sql
\i storage_privacy.sql
select pg_temp.ok('a stranger sees no chat files', pg_temp.files('d'), 'none');
select pg_temp.ok('the sender sees their own files and the chat''s', pg_temp.files('a'), '6940808.m4a,6940999.m4a,audio_1.m4a');
select pg_temp.ok('the other person sees what was sent to them, not unsent files', pg_temp.files('b'), '6940808.m4a,audio_1.m4a');
select pg_temp.ok('someone in another chat with the sender sees nothing', pg_temp.files('c'), 'none');
select pg_temp.ok('(the attack message is really sent)', pg_temp.try('c', $$insert into messages (conversation_id, sender_id, content) values ('fc000000-0000-0000-0000-0000000000ac','f0000000-0000-0000-0000-00000000000c','[AUDIO:https://x/chat-media/audio_1786106940808.m4a]')$$), '1');
select pg_temp.ok('naming a stranger''s file in a message doesn''t open it', pg_temp.files('c'), 'none');
select pg_temp.ok('a message can''t be passed off as the other person''s', pg_temp.try('c', $$update messages set sender_id = 'f0000000-0000-0000-0000-00000000000a' where conversation_id = 'fc000000-0000-0000-0000-0000000000ac'$$), 'refused');
select pg_temp.ok('the other person''s messages can''t be rewritten', pg_temp.try('b', $$update messages set content = 'x' where id = 'fd000000-0000-0000-0000-000000000001'$$), 'refused');
select pg_temp.ok('messages can still be marked as read', pg_temp.try('b', $$update messages set is_read = true where id = 'fd000000-0000-0000-0000-000000000001'$$), '1');
select pg_temp.ok('older apps can still upload voice notes', pg_temp.try('a', $$with i as (insert into storage.objects (bucket_id, name) values ('chat-media','audio_1786930750766.webm') returning 1) select * from i$$), '1');
select pg_temp.ok('people in the chat can upload to its folder', pg_temp.try('b', $$insert into storage.objects (bucket_id, name) values ('chat-media','fc000000-0000-0000-0000-0000000000ab/audio_2.m4a')$$), '1');
select pg_temp.ok('others can''t upload to its folder', pg_temp.try('c', $$insert into storage.objects (bucket_id, name) values ('chat-media','fc000000-0000-0000-0000-0000000000ab/audio_3.m4a')$$), 'refused');
select pg_temp.ok('other loose files are refused', pg_temp.try('a', $$insert into storage.objects (bucket_id, name) values ('chat-media','page.html')$$), 'refused');
select pg_temp.ok('ID uploads to your own folder work', pg_temp.try('a', $$insert into storage.objects (bucket_id, name) values ('verification-docs','f0000000-0000-0000-0000-00000000000a/id.jpg')$$), '1');
select pg_temp.ok('ID uploads to someone else''s folder are refused', pg_temp.try('b', $$insert into storage.objects (bucket_id, name) values ('verification-docs','f0000000-0000-0000-0000-00000000000a/id.jpg')$$), 'refused');
select pg_temp.ok('ID documents stay private', pg_temp.try('b', $$select 1 from storage.objects where bucket_id = 'verification-docs'$$), '0');
create policy "surprise" on storage.objects for select using (bucket_id = 'chat-media');
\set ON_ERROR_STOP off
begin;
\i storage_privacy.sql
rollback;
select pg_temp.ok('an unknown open rule stops the script', (select count(*)::text from pg_policies where policyname = 'surprise'), '1');
