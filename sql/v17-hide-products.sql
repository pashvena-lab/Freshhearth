-- FreshHearth v17: separate "Hidden" from "Sold out" (run once in Supabase -> SQL Editor -> Run)
alter table public.products add column if not exists hidden boolean not null default false;
notify pgrst, 'reload schema';
