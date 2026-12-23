-- The live columns, rules and triggers this file works on
do $$ declare t text; begin foreach t in array array['listings','marketplace_listings'] loop
  execute format('alter table %I add column if not exists description text, add column if not exists category text, add column if not exists photos text[], add column if not exists is_featured boolean not null default false, add column if not exists featured_until timestamptz, add column if not exists bumped_at timestamptz, add column if not exists is_boosted boolean default false, add column if not exists boost_expires_at timestamptz, add column if not exists campus_id text, add column if not exists created_at timestamptz not null default now()', t); end loop; end $$;
alter table listings add column if not exists rent_amount int, add column if not exists video_url text; alter table marketplace_listings add column if not exists price int, add column if not exists condition text;
alter table roommate_requests add column if not exists id uuid default gen_random_uuid(), add column if not exists user_id uuid, add column if not exists user_name text not null default 'x', add column if not exists user_avatar text, add column if not exists has_room boolean not null default false,
  add column if not exists preferred_location text not null default 'Campus Area', add column if not exists budget_max int not null default 0, add column if not exists rent_split int not null default 0, add column if not exists bio_note text not null default '', add column if not exists photos text[] not null default '{}', add column if not exists status text not null default 'active', add column if not exists created_at timestamptz not null default now();
alter table campus_events add column if not exists organizer_avatar text, add column if not exists is_organizer_verified boolean not null default true, add column if not exists is_verified boolean default false, add column if not exists created_at timestamptz not null default now(), add column if not exists attendees_count int default 0;
update campus_events set banner_url = '' where banner_url is null; alter table campus_events alter column banner_url set not null;
do $$ declare p record; begin for p in select tablename t, policyname n from pg_policies where schemaname = 'public' and tablename in ('listings','marketplace_listings','roommate_requests','campus_events') loop execute format('drop policy %I on %I', p.n, p.t); end loop; end $$;
alter table roommate_requests enable row level security; grant all on listings, marketplace_listings, roommate_requests, campus_events to anon, authenticated;
do $$ declare r record; begin for r in select * from (values ('listings','owner_id','tenant_id'), ('marketplace_listings','seller_id','buyer_id'), ('roommate_requests','user_id','user_id'), ('campus_events','organizer_id','organizer_id')) v(t, o, b) loop
  execute format('create policy "t see" on %I for select using (true)', r.t);
  execute format('create policy "t add" on %I for insert with check (auth.uid() = %I)', r.t, r.o);
  execute format('create policy "t edit" on %I for update using (auth.uid() in (%I, %I) or is_admin()) with check (auth.uid() in (%I, %I) or is_admin())', r.t, r.o, r.b, r.o, r.b); end loop; end $$;
insert into storage.buckets (id, public) values ('avatars', true), ('marketplace-photos', true), ('listing-photos', true), ('listing-videos', true), ('academic-docs', true), ('academic-vault', true), ('chat-media', false) on conflict do nothing;
do $$ declare p record; begin for p in select policyname n from pg_policies where schemaname = 'storage' and tablename = 'objects' loop execute format('drop policy %I on storage.objects', p.n); end loop; end $$;
create policy "Authenticated users upload media assets" on storage.objects for insert with check (bucket_id in ('listing-photos','academic-vault','avatars') and auth.uid() is not null);
create policy "Public view for media assets" on storage.objects for select using (bucket_id in ('listing-photos','academic-vault','avatars'));

-- A and B people, S suspended, M admin
create or replace function pg_temp.id(p text) returns text language sql as $$ select 'fd000000-0000-0000-0000-00000000000' || case p when 'A' then 'a' when 'B' then 'b' when 'S' then 'c' else 'd' end $$;
insert into auth.users (id, email) select pg_temp.id(p)::uuid, 'c' || p || '@x.co' from unnest(array['A','B','S','M']) p;
update profiles set full_name = 'Real ' || right(id::text, 1), avatar_url = 'https://a/' || right(id::text, 1), role = case when id::text = pg_temp.id('M') then 'admin' else 'student' end, is_admin = id::text = pg_temp.id('M'), is_suspended = id::text = pg_temp.id('S'), is_verified = false, campus_id = 'fulafia' where id::text like 'fd000000-%';
create or replace function pg_temp.ok(what text, got text, want text) returns text language sql as $$ select case when got = want then 'ok   ' || what else 'FAIL ' || what || ' (got ' || coalesce(got, 'null') || ')' end $$;
create or replace function pg_temp.ok(what text, got boolean, want boolean) returns text language sql as $$ select pg_temp.ok(what, got::text, want::text) $$;
create or replace function pg_temp.try(p text, q text) returns text language plpgsql as $$ declare n int; h text; r text; begin
  perform set_config('request.jwt.claim.sub', coalesce(pg_temp.id(p), ''), false); set local role authenticated;
  if q ~* 'returning' then execute q into r; else execute q; get diagnostics n = row_count; r := n; end if; reset role; perform set_config('request.jwt.claim.sub', '', false); return r;
  exception when others then get stacked diagnostics h = pg_exception_hint; reset role; perform set_config('request.jwt.claim.sub', '', false); return coalesce(nullif(h, ''), case when sqlstate = '42501' then 'refused' else 'no: ' || sqlerrm end); end $$;
create function pg_temp.c(f text default 'p.jpg') returns text language sql as $$ select 'https://res.cloudinary.com/drjomxmbv/image/upload/v1/plaza/marketplace/' || f $$;
create function pg_temp.item(p text, extra_cols text default '', extra text default '', title text default 'Good phone', price text default '5000', photos text default null) returns text language sql volatile as $$
  select pg_temp.try(p, format('insert into marketplace_listings (seller_id, title, price, photos, campus_id%s) values (%L, %L, %s, %s, ''fulafia''%s) returning is_featured || ''/'' || coalesce(is_boosted, false) || ''/'' || status', extra_cols, pg_temp.id(p), title, price, coalesce(photos, format('array[%L]', pg_temp.c())), extra)) $$;
create function pg_temp.up(p text, b text, n text) returns text language sql volatile as $$ select pg_temp.try(p, format('insert into storage.objects (bucket_id, name) values (%L, %L) returning ''saved''', b, n)) $$;

-- Pictures from the old server: one file is here, one isn't
insert into storage.objects (bucket_id, name) values ('listing-photos', 'x/1.jpg');
insert into listings (id, owner_id, title, status, rent_amount, photos, campus_id) values ('fd000000-0000-0000-0000-0000000000f1', pg_temp.id('A')::uuid, 'Old lodge', 'active', 5, array['https://images.unsplash.com/a','https://oldref.supabase.co/storage/v1/object/public/listing-photos/x/1.jpg','https://oldref.supabase.co/storage/v1/object/public/listing-photos/x/2.jpg'], 'fulafia');

select pg_temp.ok('before: item photos can''t go to our own storage', pg_temp.up('A', 'marketplace-photos', pg_temp.id('A') || '/1.jpg'), 'refused');
select pg_temp.ok('before: a free feature works', pg_temp.item('A', ', is_featured', ', true'), 'true/false/active');
select pg_temp.ok('before: a roommate post fails', pg_temp.try('A', format('insert into roommate_requests (user_id, move_in_timeline, is_verified) values (%L, ''asap'', false)', pg_temp.id('A'))) like 'no: %', true);

\i create_rules.sql
\i create_rules.sql

select pg_temp.ok('item photos can go to our own storage', pg_temp.up('A', 'marketplace-photos', pg_temp.id('A') || '/1.jpg'), 'saved');
select pg_temp.ok('lodge photos too', pg_temp.up('A', 'listing-photos', pg_temp.id('A') || '/1.jpg'), 'saved');
select pg_temp.ok('and videos', pg_temp.up('A', 'listing-videos', pg_temp.id('A') || '/video_1.mp4'), 'saved');
select pg_temp.ok('and study papers', pg_temp.up('A', 'academic-docs', pg_temp.id('A') || '/1_paper.pdf'), 'saved');
select pg_temp.ok('and profile pictures', pg_temp.up('A', 'avatars', pg_temp.id('A') || '-1.jpg'), 'saved');
select pg_temp.ok('not in someone else''s folder', pg_temp.up('B', 'listing-photos', pg_temp.id('A') || '/2.jpg') || pg_temp.up('B', 'avatars', pg_temp.id('A') || '-2.jpg') || pg_temp.up('B', 'marketplace-photos', 'loose.jpg'), 'refusedrefusedrefused');
select pg_temp.ok('not to the app download folder', pg_temp.up('A', 'apps', pg_temp.id('A') || '/plaza.apk'), 'refused');
select pg_temp.ok('photo folders take photos only', (select string_agg(id, ',' order by id) from storage.buckets where file_size_limit is not null and allowed_mime_types is not null and id like '%-photos'), 'listing-photos,marketplace-photos');

select pg_temp.ok('a normal item posts', pg_temp.item('A'), 'false/false/active');
select pg_temp.ok('no free feature or boost', pg_temp.item('A', ', is_featured, is_boosted, bumped_at', ', true, true, now()'), 'false/false/active');
select pg_temp.ok('no post dated in the future', pg_temp.try('A', format('insert into marketplace_listings (seller_id, title, price, photos, created_at) values (%L, ''Dated'', 5, array[%L], ''2030-01-01'') returning created_at < now() + interval ''1 minute''', pg_temp.id('A'), pg_temp.c())), 'true');
select pg_temp.ok('outside pictures are refused', pg_temp.item('A', photos => 'array[''https://evil.example/x.jpg'']'), 'post_photos');
select pg_temp.ok('someone else''s Cloudinary too', pg_temp.item('A', photos => 'array[''https://res.cloudinary.com/other/image/upload/x.jpg'']'), 'post_photos');
select pg_temp.ok('our own storage is fine', pg_temp.item('A', photos => 'array[''https://api.plazapro.shop/storage/v1/object/public/marketplace-photos/a/1.jpg'']'), 'false/false/active');
select pg_temp.ok('a photo is needed', pg_temp.item('A', photos => '''{}'''), 'post_photos');
select pg_temp.ok('a title is needed', pg_temp.item('A', title => '  '), 'post_title');
select pg_temp.ok('a price is needed', pg_temp.item('A', price => '0') || pg_temp.item('A', price => '-5'), 'post_pricepost_price');
select pg_temp.ok('an item with a video posts', pg_temp.item('A', ', video_url', ', ''https://res.cloudinary.com/drjomxmbv/video/upload/v1/a.mp4'''), 'false/false/active');
select pg_temp.ok('a suspended person can''t post', pg_temp.item('S'), 'post_suspended');
select pg_temp.ok('nobody posts as someone else', pg_temp.try('B', format('insert into marketplace_listings (seller_id, title, price, photos) values (%L, ''Fake one'', 5, array[%L])', pg_temp.id('A'), pg_temp.c())), 'refused');
select pg_temp.ok('a lodge posts', pg_temp.try('A', format('insert into listings (owner_id, title, rent_amount, photos) values (%L, ''My lodge'', 90000, array[%L]) returning status', pg_temp.id('A'), pg_temp.c())), 'active');

insert into marketplace_listings (id, seller_id, buyer_id, title, price, photos, status) values ('fd000000-0000-0000-0000-0000000000e1', pg_temp.id('A')::uuid, pg_temp.id('B')::uuid, 'Fan', 100, array['https://images.unsplash.com/old'], 'active');
create function pg_temp.edit(p text, what text) returns text language sql volatile as $$ select pg_temp.try(p, 'update marketplace_listings set ' || what || ' where id = ''fd000000-0000-0000-0000-0000000000e1'' returning title || ''/'' || price || ''/'' || status || ''/'' || is_featured') $$;
select pg_temp.ok('the owner edits, and an old picture may stay', pg_temp.edit('A', format('title = ''Fan 2'', price = 90, photos = photos || %L::text', pg_temp.c('2.jpg'))), 'Fan 2/90/active/false');
select pg_temp.ok('no free feature on an edit', pg_temp.edit('A', 'is_featured = true'), 'Fan 2/90/active/false');
select pg_temp.ok('no outside picture on an edit', pg_temp.edit('A', 'photos = photos || ''https://evil.example/x.jpg''::text'), 'post_photos');
select pg_temp.ok('not all photos removed', pg_temp.edit('A', 'photos = ''{}'''), 'post_photos');
select pg_temp.ok('a buyer can''t rewrite it', pg_temp.edit('B', 'price = 1'), 'refused');
select pg_temp.ok('nor give it away', pg_temp.edit('A', format('seller_id = %L', pg_temp.id('B'))), 'refused');
select pg_temp.ok('the owner sells, takes down and puts back', pg_temp.edit('A', 'status = ''sold''') || pg_temp.edit('A', 'status = ''archived''') || pg_temp.edit('A', 'status = ''active'''), 'Fan 2/90/sold/falseFan 2/90/archived/falseFan 2/90/active/false');
select pg_temp.ok('an admin features it and takes it down', pg_temp.edit('M', 'is_featured = true, status = ''delisted'''), 'Fan 2/90/delisted/true');
select pg_temp.ok('the owner can''t put that back', pg_temp.edit('A', 'status = ''active'''), 'post_removed');
select pg_temp.ok('an admin can', pg_temp.edit('M', 'status = ''active'''), 'Fan 2/90/active/true');
update marketplace_listings set is_boosted = true, boost_expires_at = now() where id = 'fd000000-0000-0000-0000-0000000000e1';
select pg_temp.ok('the payment server can boost', (select is_boosted::text from marketplace_listings where id = 'fd000000-0000-0000-0000-0000000000e1'), 'true');

select pg_temp.ok('a roommate post works, with the real name', pg_temp.try('B', format('insert into roommate_requests (user_id, user_name, move_in_timeline, room_type, is_verified, preferred_location, photos) values (%L, ''Someone famous'', ''asap'', null, true, null, array[%L]) returning user_name || ''/'' || is_verified || ''/'' || preferred_location', pg_temp.id('B'), pg_temp.c())), 'Real b/false/Anywhere near campus');
select pg_temp.ok('a roommate post can be closed', pg_temp.try('B', format('update roommate_requests set status = ''closed'' where user_id = %L returning status', pg_temp.id('B'))), 'closed');
create function pg_temp.ev(cols text, vals text) returns text language sql volatile as $$ select pg_temp.try('B', format('insert into campus_events (organizer_id, organizer_name, title, event_date, attendees_count, is_verified, is_organizer_verified, %s) values (%L, ''SUG'', ''Big party'', now() + interval ''2 days'', 900, true, true, %s) returning organizer_name || ''/'' || attendees_count || ''/'' || is_verified || ''/'' || is_organizer_verified || ''/'' || status', cols, pg_temp.id('B'), vals)) $$;
select pg_temp.ok('an event works without a banner, with no made-up numbers', pg_temp.ev('banner_url, is_free', 'null, true'), 'Real b/0/false/false/active');
select pg_temp.ok('a paid event waits for an admin', pg_temp.ev('banner_url, is_free, regular_price', ''''', false, 500'), 'Real b/0/false/false/pending_approval');
select pg_temp.ok('its organizer can''t skip that', pg_temp.try('B', 'update campus_events set status = ''cancelled'' where status = ''pending_approval'' and organizer_name = ''Real b''') || pg_temp.try('B', 'update campus_events set status = ''active'' where status = ''cancelled'' and organizer_name = ''Real b'' returning status'), '1pending_approval');
select pg_temp.ok('an admin approves it', pg_temp.try('M', 'update campus_events set status = ''active'' where status = ''pending_approval'' and organizer_name = ''Real b'' returning status'), 'active');
select pg_temp.ok('a paid event needs a price', pg_temp.ev('banner_url, is_free', ''''', false'), 'post_price');
select pg_temp.ok('the Android app''s stock banner works, other sites don''t', pg_temp.ev('banner_url', '''https://images.unsplash.com/photo-1''') || pg_temp.ev('banner_url', '''https://evil.example/1'''), 'Real b/0/false/false/activepost_photos');
select pg_temp.ok('30 posts a day, even in one go', pg_temp.try('B', format('insert into marketplace_listings (seller_id, title, price, photos) select %L, ''Item '' || g, 5, array[%L] from generate_series(1, 40) g', pg_temp.id('B'), pg_temp.c())), 'post_limit');
select pg_temp.ok('visitors can''t post', has_table_privilege('anon', 'marketplace_listings', 'insert'), false);
select pg_temp.ok('old pictures open again, only where the file is here', (select array_to_string(photos, ' ') from listings where title = 'Old lodge'), 'https://images.unsplash.com/a https://api.plazapro.shop/storage/v1/object/public/listing-photos/x/1.jpg https://oldref.supabase.co/storage/v1/object/public/listing-photos/x/2.jpg');
create policy "surprise" on storage.objects for insert with check (true);
\i create_rules.sql
