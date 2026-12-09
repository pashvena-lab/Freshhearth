-- FreshHearth: Half / Full portion prices (run once in Supabase -> SQL Editor -> Run)
alter table public.products add column if not exists price_half numeric;
alter table public.products add column if not exists price_full numeric;
-- columns from earlier updates (safe to run again)
alter table public.products add column if not exists ingredients text;
alter table public.products add column if not exists allergens text;
alter table public.products add column if not exists video_url text;
notify pgrst, 'reload schema';
