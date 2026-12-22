-- What multi_campus.sql expects from the live schema, on top of stub_schema.sql.
create table public.campuses (id text primary key, name text not null, is_active boolean default true);
insert into campuses (id, name) values ('fulafia','Federal University of Lafia'),('unilag','University of Lagos'),('abu','Ahmadu Bello University');
alter table campuses enable row level security;
create policy see on campuses for select using (true);
create policy adm on campuses for all using (public.is_admin());
grant select, insert, update, delete on campuses to anon, authenticated;
do $$ declare t text; begin foreach t in array array['profiles','listings','marketplace_listings','roommate_requests','campus_events'] loop
  execute format('create table if not exists public.%I (id uuid primary key default gen_random_uuid())', t);
  execute format('alter table public.%I add column if not exists campus_id text default ''fulafia'' references public.campuses(id)', t);
  execute format('grant select, insert, update on public.%I to authenticated', t);
end loop; end $$;
alter table profiles add column if not exists user_type text, add column if not exists updated_at timestamptz;
create table if not exists auth.users (id uuid primary key, email text);
alter table auth.users add column if not exists raw_user_meta_data jsonb default '{}', add column if not exists phone text;
create table public.campus_waitlist (id uuid primary key default gen_random_uuid(), full_name text, email text, metadata jsonb default '{}', ticket_number text, campus_role text, department text);
