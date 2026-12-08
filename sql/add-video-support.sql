-- ============================================================
-- V11: product videos (safe to run more than once)
-- Paste into Supabase > SQL Editor > Run
-- ============================================================
alter table public.products add column if not exists video_url text;

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('product-videos','product-videos', true, 31457280, array['video/mp4','video/webm','video/quicktime'])
on conflict (id) do update set public = true, file_size_limit = 31457280,
  allowed_mime_types = array['video/mp4','video/webm','video/quicktime'];

drop policy if exists "product videos public read" on storage.objects;
create policy "product videos public read" on storage.objects
  for select using (bucket_id = 'product-videos');

drop policy if exists "product videos admin insert" on storage.objects;
create policy "product videos admin insert" on storage.objects
  for insert to authenticated with check (bucket_id = 'product-videos' and public.is_admin());

drop policy if exists "product videos admin update" on storage.objects;
create policy "product videos admin update" on storage.objects
  for update to authenticated using (bucket_id = 'product-videos' and public.is_admin());

drop policy if exists "product videos admin delete" on storage.objects;
create policy "product videos admin delete" on storage.objects
  for delete to authenticated using (bucket_id = 'product-videos' and public.is_admin());
