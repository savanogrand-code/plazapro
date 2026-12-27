-- Runs after shop.sql
\set ON_ERROR_STOP 1
begin;
\i chats.sql
commit;
begin;
\i chats.sql
commit;
create or replace function pg_temp.id(n int) returns uuid language sql as $$ select ('54000000-0000-0000-0000-' || lpad(n::text, 12, '0'))::uuid $$; -- 1 and 2 have a chat (100), 1 and 3 another (101)
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got is not distinct from want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ', want ' || coalesce(want, 'null') || ')' end $$;
create or replace function pg_temp.try(n int, q text) returns text language plpgsql as $$ declare r text; begin
  perform set_config('request.jwt.claim.sub', case when n = 0 then '' else pg_temp.id(n)::text end, false);
  if n = 0 then set local role anon; else set local role authenticated; end if;
  execute q into r; reset role; perform set_config('request.jwt.claim.sub', '', false); return r;
  exception when others then reset role; perform set_config('request.jwt.claim.sub', '', false); return case when sqlstate = '42501' then 'refused' else 'no: ' || sqlerrm end; end $$;
insert into auth.users (id, email) select pg_temp.id(n), 'chat' || n || '@x.co' from generate_series(1, 9) n;
set session_replication_role = replica;
insert into profiles (id, full_name) select pg_temp.id(n), 'P' || n from generate_series(1, 9) n on conflict (id) do nothing;
insert into conversations (id, participant_1, participant_2) values (pg_temp.id(100), pg_temp.id(1), pg_temp.id(2)), (pg_temp.id(101), pg_temp.id(3), pg_temp.id(1));
insert into messages (id, conversation_id, sender_id, content, is_read) values
  (pg_temp.id(200), pg_temp.id(100), pg_temp.id(2), 'Hello', false), (pg_temp.id(201), pg_temp.id(100), pg_temp.id(2), 'Still there?', false),
  (pg_temp.id(202), pg_temp.id(100), pg_temp.id(2), 'Old', true), (pg_temp.id(203), pg_temp.id(100), pg_temp.id(1), 'Mine', false), (pg_temp.id(204), pg_temp.id(101), pg_temp.id(3), 'Other chat', false);
insert into listings (id, owner_id, title, status, video_url) values (pg_temp.id(300), pg_temp.id(2), 'With a video', 'active', 'https://res.cloudinary.com/drjomxmbv/video/upload/v1/a.mp4');
set session_replication_role = origin;

revoke update on messages from public, anon, authenticated; grant update (is_read) on messages to authenticated; -- as storage_privacy.sql leaves it; other tests open it up

select pg_temp.ok('counts per chat, without your own and the read ones', pg_temp.try(1, 'select my_unread()'), jsonb_build_object(pg_temp.id(100), 2, pg_temp.id(101), 1)::text);
select pg_temp.ok('the other side sees theirs', pg_temp.try(2, 'select my_unread()'), jsonb_build_object(pg_temp.id(100), 1)::text);
select pg_temp.ok('nothing waiting', pg_temp.try(4, 'select my_unread()'), '{}');
select pg_temp.ok('visitors can''t ask', pg_temp.try(0, 'select my_unread()'), 'refused');
select pg_temp.ok('a reply in the same chat', pg_temp.try(1, format('insert into messages (conversation_id, sender_id, content, reply_to) values (%L, %L, ''Yes'', %L) returning reply_to', pg_temp.id(100), pg_temp.id(1), pg_temp.id(200))), pg_temp.id(200)::text);
select pg_temp.ok('a message of another chat can''t be quoted, the words still go', pg_temp.try(2, format('insert into messages (conversation_id, sender_id, content, reply_to) values (%L, %L, ''Hm'', %L) returning coalesce(reply_to::text, ''none'')', pg_temp.id(100), pg_temp.id(2), pg_temp.id(204))), 'none');
select pg_temp.ok('nor one that doesn''t exist', pg_temp.try(1, format('insert into messages (conversation_id, sender_id, content, reply_to) values (%L, %L, ''Hm'', %L) returning coalesce(reply_to::text, ''none'')', pg_temp.id(100), pg_temp.id(1), pg_temp.id(999))), 'none');
select pg_temp.ok('older apps send as before', pg_temp.try(1, format('insert into messages (conversation_id, sender_id, content) values (%L, %L, ''Plain'') returning content', pg_temp.id(100), pg_temp.id(1))), 'Plain');
select pg_temp.ok('a reply can''t be changed later', pg_temp.try(1, format('update messages set reply_to = %L where content = ''Plain'' returning ''changed''', pg_temp.id(204))), 'refused');
delete from messages where id = pg_temp.id(200);
select pg_temp.ok('removing a message keeps its answer', (select coalesce(reply_to::text, 'none') from messages where content = 'Yes' and conversation_id = pg_temp.id(100)), 'none');
select pg_temp.ok('only the team opens the post page', pg_temp.try(1, format('select console_post(''housing'', %L) ->> ''video''', pg_temp.id(300))), 'refused');
set session_replication_role = replica; update profiles set is_admin = true, role = 'super_admin' where id = pg_temp.id(9); set session_replication_role = origin;
select set_config('request.jwt.claims', '{"aal":"aal2","role":"authenticated"}', false) \g /dev/null
select pg_temp.ok('and gets the video', pg_temp.try(9, format('select console_post(''housing'', %L) ->> ''video''', pg_temp.id(300))), 'https://res.cloudinary.com/drjomxmbv/video/upload/v1/a.mp4');
