-- ----------------------------------------------------------------------------
-- Storage Bucket for Chat Media (Audio, Photos)
-- ----------------------------------------------------------------------------

insert into storage.buckets (id, name, public) 
values ('chat-media', 'chat-media', true);

create policy "Anyone can view chat media."
  on storage.objects for select
  using ( bucket_id = 'chat-media' );

create policy "Users can upload their own chat media."
  on storage.objects for insert
  with check ( bucket_id = 'chat-media' and auth.uid() = owner );
