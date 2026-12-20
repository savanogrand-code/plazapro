-- Plaza v2 · in-app notifications
-- Run once on the self-hosted database (SQL editor or psql). Safe to re-run.
--
-- 1. Closes a hole: the old INSERT policy was `with check (true)`, so any
--    signed-in user could write fake notifications (e.g. "Payment failed,
--    tap here") into anyone's inbox. Now only the server writes them.
-- 2. Adds triggers that create notifications for: new chat messages,
--    roommate requests and replies, tickets issued, KYC decisions.

drop policy if exists "Users and system can insert notifications" on public.notifications;
-- No client INSERT policy: inserts come from the SECURITY DEFINER function
-- below or the service role (edge functions), both of which bypass RLS.

create or replace function public.plaza_notify(
  p_user uuid, p_type text, p_title text, p_body text, p_data jsonb default '{}'::jsonb
) returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_user is null then return; end if;
  if exists (select 1 from profiles where id = p_user and notifications_enabled = false) then return; end if;
  insert into notifications (user_id, type, title, body, data)
  values (p_user, p_type, left(p_title, 120), left(p_body, 280), coalesce(p_data, '{}'::jsonb));
end $$;
revoke all on function public.plaza_notify(uuid, text, text, text, jsonb) from public, anon, authenticated;

-- Chat: notify the other participant. Collapses bursts: if they already have
-- an unread notification for this conversation, update it instead.
create or replace function public.trg_notify_message() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_to uuid; v_name text; v_existing uuid;
  v_preview text := coalesce(nullif(new.content, ''), case when new.media_url is not null then 'Sent a photo' else '' end);
begin
  select case when participant_1 = new.sender_id then participant_2 else participant_1 end
    into v_to from conversations where id = new.conversation_id;
  if v_to is null or v_to = new.sender_id then return new; end if;
  select coalesce(full_name, 'Someone') into v_name from profiles where id = new.sender_id;

  select id into v_existing from notifications
   where user_id = v_to and type = 'chat' and is_read = false
     and data->>'conversation_id' = new.conversation_id::text
   limit 1;
  if v_existing is not null then
    update notifications set title = v_name, body = left(v_preview, 280), created_at = now() where id = v_existing;
  else
    perform plaza_notify(v_to, 'chat', v_name, v_preview,
      jsonb_build_object('conversation_id', new.conversation_id, 'route', '/chats/' || new.conversation_id));
  end if;
  return new;
end $$;
drop trigger if exists notify_message on public.messages;
create trigger notify_message after insert on public.messages
  for each row execute function public.trg_notify_message();

-- Roommates: new request -> receiver; accepted/declined -> sender.
create or replace function public.trg_notify_handshake() returns trigger
language plpgsql security definer set search_path = public as $$
declare v_name text;
begin
  if tg_op = 'INSERT' then
    select coalesce(full_name, 'A student') into v_name from profiles where id = new.sender_id;
    perform plaza_notify(new.receiver_id, 'roommate', 'New roommate request',
      v_name || ' wants to room with you' || coalesce(' (' || new.compatibility_score || '% match)', ''),
      jsonb_build_object('handshake_id', new.id, 'route', '/roommates/requests'));
  elsif new.status is distinct from old.status and new.status in ('accepted', 'declined') then
    select coalesce(full_name, 'They') into v_name from profiles where id = new.receiver_id;
    perform plaza_notify(new.sender_id, 'roommate',
      case when new.status = 'accepted' then 'Request accepted' else 'Request declined' end,
      case when new.status = 'accepted' then v_name || ' accepted. You can now see their contact details.'
           else v_name || ' passed on your request.' end,
      jsonb_build_object('handshake_id', new.id, 'route', '/roommates/requests'));
  end if;
  return new;
end $$;
drop trigger if exists notify_handshake on public.roommate_handshakes;
create trigger notify_handshake after insert or update of status on public.roommate_handshakes
  for each row execute function public.trg_notify_handshake();

-- Tickets: confirmation to the holder (free RSVP and paid).
create or replace function public.trg_notify_ticket() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  perform plaza_notify(new.user_id, 'ticket', 'You''re going! 🎟️',
    coalesce(new.event_title, 'Your event') || ' · ' || to_char(new.event_date at time zone 'Africa/Lagos', 'Dy DD Mon, HH12:MI AM'),
    jsonb_build_object('ticket_id', new.id, 'route', '/tickets/' || new.id));
  return new;
end $$;
drop trigger if exists notify_ticket on public.event_tickets;
create trigger notify_ticket after insert on public.event_tickets
  for each row execute function public.trg_notify_ticket();

-- KYC: approval / rejection.
create or replace function public.trg_notify_kyc() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if new.status is distinct from old.status then
    if new.status in ('approved', 'verified') then
      perform plaza_notify(new.user_id, 'verification', 'You''re verified ✓',
        'Your verified badge is now live on your profile and listings.', '{"route":"/profile"}');
    elsif new.status = 'rejected' then
      perform plaza_notify(new.user_id, 'verification', 'Verification needs another look',
        coalesce(new.rejection_reason, 'Please check your documents and resubmit.'), '{"route":"/verification"}');
    end if;
  end if;
  return new;
end $$;
drop trigger if exists notify_kyc on public.user_kyc;
create trigger notify_kyc after update of status on public.user_kyc
  for each row execute function public.trg_notify_kyc();

-- Housekeeping: keep at most 90 days.
create or replace function public.prune_notifications() returns void
language sql security definer set search_path = public as $$
  delete from notifications where created_at < now() - interval '90 days';
$$;
