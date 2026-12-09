-- FreshHearth v19 — run once in Supabase -> SQL Editor -> Run (safe to run again)

-- earlier columns, in case they were not added yet
alter table public.products add column if not exists price_half numeric;
alter table public.products add column if not exists price_full numeric;
alter table public.products add column if not exists ingredients text;
alter table public.products add column if not exists allergens text;
alter table public.products add column if not exists video_url text;
alter table public.products add column if not exists hidden boolean not null default false;
update public.products set category = 'chicken' where category = 'mutton';

-- product videos: storage folder the admin uploads into (30 MB per video)
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('product-videos','product-videos', true, 31457280, array['video/mp4','video/webm','video/quicktime'])
on conflict (id) do update set public = true, file_size_limit = 31457280,
  allowed_mime_types = array['video/mp4','video/webm','video/quicktime'];
drop policy if exists "product videos public read" on storage.objects;
create policy "product videos public read" on storage.objects for select using (bucket_id = 'product-videos');
drop policy if exists "product videos admin insert" on storage.objects;
create policy "product videos admin insert" on storage.objects for insert to authenticated with check (bucket_id = 'product-videos' and public.is_admin());
drop policy if exists "product videos admin update" on storage.objects;
create policy "product videos admin update" on storage.objects for update to authenticated using (bucket_id = 'product-videos' and public.is_admin());
drop policy if exists "product videos admin delete" on storage.objects;
create policy "product videos admin delete" on storage.objects for delete to authenticated using (bucket_id = 'product-videos' and public.is_admin());

-- push notifications: phones that turned notifications on
create table if not exists public.push_subs (
  endpoint   text primary key,
  p256dh     text not null,
  auth       text not null,
  user_id    uuid,
  ua         text,
  created_at timestamptz not null default now(),
  last_seen  timestamptz not null default now()
);
alter table public.push_subs enable row level security;
drop policy if exists "push subs admin read" on public.push_subs;
create policy "push subs admin read" on public.push_subs for select using (public.is_admin());
drop policy if exists "push subs admin delete" on public.push_subs;
create policy "push subs admin delete" on public.push_subs for delete using (public.is_admin());

-- customers save their phone through this function only (they cannot read anyone else's)
create or replace function public.save_push_sub(p_endpoint text, p_p256dh text, p_auth text, p_ua text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if p_endpoint is null or p_endpoint !~ '^https://' or length(p_endpoint) > 1000
     or coalesce(length(p_p256dh),0) not between 20 and 200 or coalesce(length(p_auth),0) not between 8 and 100 then
    raise exception 'invalid subscription';
  end if;
  insert into public.push_subs (endpoint, p256dh, auth, user_id, ua)
  values (p_endpoint, p_p256dh, p_auth, auth.uid(), left(p_ua, 300))
  on conflict (endpoint) do update
    set p256dh = excluded.p256dh, auth = excluded.auth,
        user_id = coalesce(excluded.user_id, public.push_subs.user_id), last_seen = now();
end $$;
revoke all on function public.save_push_sub(text,text,text,text) from public;
grant execute on function public.save_push_sub(text,text,text,text) to anon, authenticated;

notify pgrst, 'reload schema';
