-- One sample dish belongs to a kitchen that doesn't exist, so nobody can see it. This removes it and makes sure it can't happen again:
-- a dish then always needs a real kitchen, and goes away with it. Safe to run again.
do $$
declare lost int; samples int;
begin
  select count(*), count(*) filter (where id::text like 'f1a00001-%' and kitchen_id::text like 'c1a00001-%') into lost, samples
    from public.food_items f where not exists (select 1 from public.kitchen_chefs k where k.id = f.kitchen_id);
  if lost > 1 or lost <> samples then raise exception 'Expected at most the one sample dish without a kitchen, found % (% samples). Nothing was changed.', lost, samples; end if;
  delete from public.food_items f where not exists (select 1 from public.kitchen_chefs k where k.id = f.kitchen_id);
  if not exists (select 1 from pg_constraint where conrelid = 'public.food_items'::regclass and conname = 'food_items_kitchen_fk') then
    alter table public.food_items add constraint food_items_kitchen_fk foreign key (kitchen_id) references public.kitchen_chefs(id) on delete cascade;
  end if;
  raise notice 'Removed % dish.', lost;
end $$;
