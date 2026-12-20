-- Plaza v2 · push notifications. Run after notifications.sql. Safe to re-run.

-- One row per device (a user can have phone + laptop).
create table if not exists public.push_tokens (
  token      text primary key,
  user_id    uuid not null references public.profiles(id) on delete cascade,
  platform   text not null default 'unknown', -- android | ios | web
  updated_at timestamptz not null default now()
);
create index if not exists idx_push_tokens_user on public.push_tokens(user_id);
alter table public.push_tokens enable row level security;

drop policy if exists "Own push tokens" on public.push_tokens;
create policy "Own push tokens" on public.push_tokens
  for all using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Register (or move) a device token to the current user. A token that was
-- signed in as someone else on a shared device is re-assigned, which the
-- RLS policy alone would not allow.
create or replace function public.register_push_token(p_token text, p_platform text default 'unknown')
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Not signed in'; end if;
  insert into push_tokens (token, user_id, platform, updated_at)
  values (p_token, auth.uid(), coalesce(p_platform, 'unknown'), now())
  on conflict (token) do update set user_id = excluded.user_id, platform = excluded.platform, updated_at = now();
end $$;
revoke all on function public.register_push_token(text, text) from public, anon;
grant execute on function public.register_push_token(text, text) to authenticated;

-- Every new notification → send-push "deliver" (pg_net, async, non-blocking).
create or replace function public.trg_push_notification() returns trigger
language plpgsql security definer set search_path = public, extensions as $$
declare v_key text;
begin
  select value into v_key from platform_secrets where key = 'service_role_key';
  if v_key is null then return new; end if;
  perform net.http_post(
    url := 'https://api.plazapro.shop/functions/v1/send-push',
    headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer ' || v_key),
    body := jsonb_build_object('action', 'deliver', 'notification_id', new.id)
  );
  return new;
exception when others then
  return new; -- never block the insert because push is down
end $$;

drop trigger if exists push_notification on public.notifications;
create trigger push_notification after insert on public.notifications
  for each row execute function public.trg_push_notification();
