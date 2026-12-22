\set ON_ERROR_STOP 0
\pset tuples_only on
\pset format unaligned
-- users: A student, B landlord, C stranger
insert into profiles (id, full_name, email, phone_number, nin_url) values
 ('aaaaaaaa-0000-0000-0000-000000000001','Ada','ada@x.com','0801','nin-a'),
 ('bbbbbbbb-0000-0000-0000-000000000002','Bola','bola@x.com','0802','nin-b'),
 ('cccccccc-0000-0000-0000-000000000003','Chi','chi@x.com','0803','nin-c');
insert into conversations (id, participant_1, participant_2) values ('11111111-0000-0000-0000-000000000001','aaaaaaaa-0000-0000-0000-000000000001','bbbbbbbb-0000-0000-0000-000000000002');
insert into campus_events (id, title, event_date, status, is_free, capacity) values
 ('eeeeeeee-0000-0000-0000-000000000001','Party', now()+interval '2 days','active', true, 2),
 ('eeeeeeee-0000-0000-0000-000000000002','Pending', now()+interval '2 days','pending_approval', true, 10);
insert into listings (title, status) values ('Open room','active'), ('Rented room','rented');

\echo '--- 1. chat message -> notification for B, 3 msgs collapse to 1'
insert into messages (conversation_id, sender_id, content) values ('11111111-0000-0000-0000-000000000001','aaaaaaaa-0000-0000-0000-000000000001','hi'),('11111111-0000-0000-0000-000000000001','aaaaaaaa-0000-0000-0000-000000000001','you there?'),('11111111-0000-0000-0000-000000000001','aaaaaaaa-0000-0000-0000-000000000001','ok');
select 'B chat notifs='||count(*)||' body='||max(body) from notifications where user_id='bbbbbbbb-0000-0000-0000-000000000002' and type='chat';
\echo '--- 2. push trigger fired per notification insert'
select 'net calls='||count(*) from net.calls;

\echo '--- 3. free ticket RPC as A'
set role authenticated; select set_config('request.jwt.claim.sub','aaaaaaaa-0000-0000-0000-000000000001',false);
select 'claim1 ok' from (select public.claim_free_event_ticket('eeeeeeee-0000-0000-0000-000000000001')) x;
select 'claim twice ->' ; select public.claim_free_event_ticket('eeeeeeee-0000-0000-0000-000000000001');
select 'claim pending event ->'; select public.claim_free_event_ticket('eeeeeeee-0000-0000-0000-000000000002');
reset role;
select 'A ticket notifs='||count(*) from notifications where user_id='aaaaaaaa-0000-0000-0000-000000000001' and type='ticket';

\echo '--- 4. handshake -> notifs'
insert into roommate_handshakes (id, sender_id, receiver_id, compatibility_score) values ('22222222-0000-0000-0000-000000000001','aaaaaaaa-0000-0000-0000-000000000001','cccccccc-0000-0000-0000-000000000003', 87);
select 'C got: '||title||' / '||body from notifications where user_id='cccccccc-0000-0000-0000-000000000003';

\echo '--- 5. privacy: anon'
set role anon; select set_config('request.jwt.claim.sub','',false);
select 'anon select * ->'; select * from profiles limit 1;
select 'anon public cols rows='||count(full_name) from profiles;
select 'anon email ->'; select email from profiles limit 1;
select 'anon listings visible='||string_agg(title, ',') from listings;
select 'anon events visible='||string_agg(title, ',') from campus_events;
select 'anon notify() ->'; select public.plaza_notify('aaaaaaaa-0000-0000-0000-000000000001','x','fake','phish');
select 'anon insert notification ->'; insert into notifications (user_id,title,body) values ('aaaaaaaa-0000-0000-0000-000000000001','fake','phish');
reset role;

\echo '--- 6. privacy: authenticated'
set role authenticated; select set_config('request.jwt.claim.sub','aaaaaaaa-0000-0000-0000-000000000001',false);
select 'A my profile email='||email||' nin='||nin_url from public.get_my_profile();
select 'A -> B phone (chat exists)='||coalesce(public.get_contact_phone('bbbbbbbb-0000-0000-0000-000000000002'),'NULL');
select 'A -> C phone (pending handshake)='||coalesce(public.get_contact_phone('cccccccc-0000-0000-0000-000000000003'),'NULL');
select 'A update own bio ->'; update profiles set bio='hello', phone_number='0809' where id='aaaaaaaa-0000-0000-0000-000000000001';
select 'A insert notification for C ->'; insert into notifications (user_id,title,body) values ('cccccccc-0000-0000-0000-000000000003','fake','phish');
select 'A sees events='||string_agg(title, ',') from campus_events;
reset role;
update roommate_handshakes set status='accepted' where id='22222222-0000-0000-0000-000000000001';
select 'A got: '||title from notifications where user_id='aaaaaaaa-0000-0000-0000-000000000001' and type='roommate';
set role authenticated; select set_config('request.jwt.claim.sub','aaaaaaaa-0000-0000-0000-000000000001',false);
select 'A -> C phone (accepted)='||coalesce(public.get_contact_phone('cccccccc-0000-0000-0000-000000000003'),'NULL');
select set_config('request.jwt.claim.sub','cccccccc-0000-0000-0000-000000000003',false);
select 'C -> B phone (no relation)='||coalesce(public.get_contact_phone('bbbbbbbb-0000-0000-0000-000000000002'),'NULL');
select 'C register push token ->'; select public.register_push_token('tok-c','android');
reset role;
select 'push_tokens: '||string_agg(token||'='||user_id, ',') from push_tokens;

\echo '--- 7. KYC + opt-out'
insert into user_kyc (user_id, status) values ('bbbbbbbb-0000-0000-0000-000000000002','pending');
update user_kyc set status='rejected', rejection_reason='Blurry selfie' where user_id='bbbbbbbb-0000-0000-0000-000000000002';
select 'B kyc notif: '||title||' / '||body from notifications where user_id='bbbbbbbb-0000-0000-0000-000000000002' and type='verification';
update profiles set notifications_enabled=false where id='cccccccc-0000-0000-0000-000000000003';
insert into roommate_handshakes (sender_id, receiver_id) values ('bbbbbbbb-0000-0000-0000-000000000002','cccccccc-0000-0000-0000-000000000003');
select 'C notifs after opt-out (still 1)='||count(*) from notifications where user_id='cccccccc-0000-0000-0000-000000000003';

\echo '--- policies that read profiles.is_admin work for ordinary users'
create table public.policy_probe (id int); insert into public.policy_probe values (1);
alter table public.policy_probe enable row level security;
grant select on public.policy_probe to authenticated;
create policy everyone on public.policy_probe for select using (true);
create policy admins on public.policy_probe for all using (exists (select 1 from public.profiles where id = auth.uid() and is_admin));
begin; set local role authenticated; select 'probe rows = ' || count(*) from public.policy_probe; rollback;
begin; set local role authenticated; select 'admin_profiles rows for a non-admin = ' || count(*) from public.admin_profiles(); rollback;
begin; set local role authenticated; select email from public.profiles limit 1; rollback;
