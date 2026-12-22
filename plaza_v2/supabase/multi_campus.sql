-- More than one campus. Safe to run again. See MULTI_CAMPUS_PLAN.md, step 2.
-- Existing people and listings are not touched: all of them are on FULAFIA.

-- ── 1. Only campuses with people are open ─────────────────────────────────
-- Closes every campus nobody uses, except FULAFIA. Runs only the first time
-- (while the guard below doesn't exist), so a re-run never closes a campus an admin opened.
do $$
begin
  if to_regprocedure('public.check_campus_open()') is null then
    update public.campuses c set is_active = false
     where c.id <> 'fulafia'
       and not exists (select 1 from public.profiles p where p.campus_id = c.id)
       and not exists (select 1 from public.listings l where l.campus_id = c.id)
       and not exists (select 1 from public.marketplace_listings m where m.campus_id = c.id)
       and not exists (select 1 from public.roommate_requests r where r.campus_id = c.id)
       and not exists (select 1 from public.campus_events e where e.campus_id = c.id);
  end if;
end $$;

-- ── 2. People can only join, and post to, a campus that is open ───────────
-- Staff may prepare a campus before opening it. Rows already on a campus that
-- closes later can still be edited.
create or replace function public.check_campus_open() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  new.campus_id := coalesce(new.campus_id, 'fulafia');
  if tg_op = 'UPDATE' and new.campus_id is not distinct from old.campus_id then
    return new;
  end if;
  if exists (select 1 from public.campuses where id = new.campus_id and is_active)
     or auth.role() = 'service_role' or public.is_admin() then
    return new;
  end if;
  raise exception 'That campus is not open on Plaza yet.' using errcode = 'P0001', hint = 'campus_not_open';
end $$;

do $$
declare t text;
begin
  foreach t in array array['profiles', 'listings', 'marketplace_listings', 'roommate_requests', 'campus_events'] loop
    execute format('drop trigger if exists trg_check_campus_open on public.%I', t);
    execute format('create trigger trg_check_campus_open before insert or update of campus_id on public.%I
                    for each row execute function public.check_campus_open()', t);
  end loop;
end $$;

-- ── 3. New accounts use the campus chosen at sign-up ──────────────────────
-- Same as the live function, except campus_id. An unknown or closed campus
-- becomes FULAFIA, so a bad value can never stop someone signing up.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_full_name text;
  v_phone     text;
  v_campus    text;
begin
  v_full_name := coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name',
                          split_part(new.email, '@', 1), 'Plaza member');
  v_phone := coalesce(new.raw_user_meta_data->>'phone', new.phone, '');
  select id into v_campus from public.campuses
   where id = new.raw_user_meta_data->>'campus_id' and is_active;

  insert into public.profiles (id, full_name, email, phone, phone_number, role, user_type,
                               is_verified, verification_status, campus_id, created_at, updated_at)
  values (new.id, v_full_name, new.email, v_phone, v_phone, 'user', 'user',
          false, 'unverified', coalesce(v_campus, 'fulafia'), now(), now())
  on conflict (id) do update set email = excluded.email, updated_at = now();
  return new;
end $$;

-- ── 4. Waitlist email ─────────────────────────────────────────────────────
-- The live version still called the old, paused Supabase project and sent this
-- server's service key with it, so the email never went out. Now it calls this server.
create or replace function public.notify_waitlist_pioneer_email() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_email text := coalesce(new.email, new.metadata->>'email');
  v_key   text;
begin
  if v_email is null or v_email !~* '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$' then return new; end if;
  select value into v_key from public.platform_secrets where key = 'service_role_key' limit 1;
  if v_key is null or length(v_key) <= 20 then return new; end if;
  perform net.http_post(
    url := 'https://api.plazapro.shop/functions/v1/send-email',
    headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer ' || v_key),
    body := jsonb_build_object('template_id', 'welcome_pioneer', 'to', v_email, 'vars', jsonb_build_object(
      'name', new.full_name,
      'ticket_number', coalesce(new.ticket_number, 'VIP-PLAZA-#0500'),
      'campus_role', coalesce(new.campus_role, 'Member'),
      'department', coalesce(new.department, ''))));
  return new;
exception when others then
  return new; -- an email problem must never block joining the waitlist
end $$;
