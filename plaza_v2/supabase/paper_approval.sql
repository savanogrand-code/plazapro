-- Study papers wait for an admin before students see them (safe to run more than once).
-- Run before installing the new process-academic-material and before merging the matching admin page.
-- Undo:
--   drop trigger if exists trg_paper_approval on public.academic_materials;
--   drop policy if exists "Papers wait for approval" on public.academic_materials;

-- The typed words, where the drawings are, and the private paths of the original photos. For admins checking a paper.
alter table public.academic_materials add column if not exists paper jsonb;
comment on column public.academic_materials.paper is 'Typed paper: {text, drawings, photos}. Photos are paths in the private paper-photos bucket.';

-- First run only: papers people can already see stay visible. Later runs must not approve anything.
do $$ begin
  if not exists (select 1 from pg_trigger where tgname = 'trg_paper_approval' and tgrelid = 'public.academic_materials'::regclass) then
    update public.academic_materials set is_verified = true where not is_verified and hidden_at is null;
  end if;
end $$;

create or replace function public.paper_approval() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  -- No signed-in person: the server itself. Admins decide.
  if auth.uid() is null or public.is_admin() then return new; end if;

  if tg_op = 'INSERT' then
    new.is_verified := false;
    new.uploader_id := auth.uid();
    new.download_count := 0;
    new.upvote_count := 0;
    new.hidden_at := null;
    if new.uploader_role ilike '%admin%' then new.uploader_role := 'Student Contributor'; end if;
    return new;
  end if;

  new.uploader_id := old.uploader_id;
  new.hidden_at := old.hidden_at;
  if new.uploader_role ilike '%admin%' then new.uploader_role := old.uploader_role; end if;
  -- Counting a download or a vote changes nothing here. Any other change needs a new look.
  new.is_verified := old.is_verified and
    (to_jsonb(new) - '{is_verified,download_count,upvote_count}'::text[]) = (to_jsonb(old) - '{is_verified,download_count,upvote_count}'::text[]);
  return new;
end $$;


drop trigger if exists trg_paper_approval on public.academic_materials;
create trigger trg_paper_approval before insert or update on public.academic_materials
  for each row execute function public.paper_approval();

-- Restrictive: applies on top of the "viewable by everyone" policies. The person who sent a paper still sees it.
drop policy if exists "Papers wait for approval" on public.academic_materials;
create policy "Papers wait for approval" on public.academic_materials
  as restrictive for select using (is_verified or uploader_id = auth.uid() or public.is_admin());

-- Original photos: only admins open or delete them. Only the server adds them.
insert into storage.buckets (id, name, public) values ('paper-photos', 'paper-photos', false)
  on conflict (id) do update set public = false;
drop policy if exists "Admins see original paper photos" on storage.objects;
create policy "Admins see original paper photos" on storage.objects for select to authenticated
  using (bucket_id = 'paper-photos' and public.is_admin());
drop policy if exists "Admins delete original paper photos" on storage.objects;
create policy "Admins delete original paper photos" on storage.objects for delete to authenticated
  using (bucket_id = 'paper-photos' and public.is_admin());

notify pgrst, 'reload schema';
