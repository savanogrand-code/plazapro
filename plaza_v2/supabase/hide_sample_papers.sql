-- Hides the 8 sample study materials that have no real paper behind them (safe to run more than once).
-- 6 link to stock photos and 2 to files that were lost with the old project. Nothing is deleted.
-- Undo:  update public.academic_materials set hidden_at = null where id::text like 'a1111111-%';

alter table public.academic_materials add column if not exists hidden_at timestamptz;
comment on column public.academic_materials.hidden_at is 'When set, nobody sees this paper in the app or the admin page.';

-- Restrictive: applies on top of the "viewable by everyone" and admin policies
drop policy if exists "Hidden materials stay hidden" on public.academic_materials;
create policy "Hidden materials stay hidden" on public.academic_materials
  as restrictive for select using (hidden_at is null);

-- The link is checked too, so a sample that has since been replaced with a real paper stays visible
update public.academic_materials
   set hidden_at = now()
 where hidden_at is null
   and id in ('a1111111-0001-4000-8000-000000000001', 'a1111111-0002-4000-8000-000000000002',
              'a1111111-0003-4000-8000-000000000003', 'a1111111-0004-4000-8000-000000000004',
              'a1111111-0005-4000-8000-000000000005', 'a1111111-0006-4000-8000-000000000006',
              'a1111111-0007-4000-8000-000000000007', 'a1111111-0008-4000-8000-000000000008')
   and (file_url like 'https://images.unsplash.com/%' or file_url like 'https://uroekdmwwuqfllalhbma.supabase.co/%');

notify pgrst, 'reload schema';
