-- ============================================================
-- FreshHearth: run this ONCE in Supabase -> SQL Editor -> New query -> Run
-- Safe to run again (it will not duplicate anything).
-- Admin emails: Uffanmanzoor786@gmail.com and freshhearth2026@gmail.com
-- ============================================================

-- 0. Extra order columns (ignored if they already exist)
alter table public.orders add column if not exists rating int;
alter table public.orders add column if not exists rating_comment text;

-- 1. Who is the admin?
create or replace function public.is_admin() returns boolean
language sql stable as $$
  select lower(coalesce(auth.email(), '')) in ('uffanmanzoor786@gmail.com','freshhearth2026@gmail.com');
$$;

-- 2. Products
create table if not exists public.products (
  id bigint generated always as identity primary key,
  created_at timestamptz default now(),
  category text not null default 'chicken',
  name text not null,
  description text default '',
  base_price numeric(8,2) not null default 0,
  badge text default '',
  emoji text default '🍞',
  photo text,                       -- small compressed photo (data URL)
  available boolean not null default true,
  sort int not null default 0
);
alter table public.products enable row level security;
drop policy if exists "products read" on public.products;
drop policy if exists "products admin write" on public.products;
create policy "products read" on public.products for select using (true);
create policy "products admin write" on public.products for all
  using (public.is_admin()) with check (public.is_admin());

-- 3. Reviews (shop feedback + product reviews)
create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  created_at timestamptz default now(),
  kind text not null default 'shop',          -- 'shop' or 'product'
  product_id bigint,                          -- set when kind = 'product'
  user_email text not null,
  name text not null,
  stars int not null check (stars between 1 and 5),
  title text default '',
  body text default '',
  photos jsonb default '[]'::jsonb,
  verified boolean default false
);
alter table public.reviews enable row level security;
drop policy if exists "reviews read" on public.reviews;
drop policy if exists "reviews insert own" on public.reviews;
drop policy if exists "reviews delete own or admin" on public.reviews;
create policy "reviews read" on public.reviews for select using (true);
create policy "reviews insert own" on public.reviews for insert
  with check (auth.role() = 'authenticated' and lower(user_email) = lower(auth.email()));
create policy "reviews delete own or admin" on public.reviews for delete
  using (public.is_admin() or lower(user_email) = lower(auth.email()));

-- 4. Orders: let the admin see ALL orders and change status
drop policy if exists "orders admin read" on public.orders;
drop policy if exists "orders admin update" on public.orders;
create policy "orders admin read" on public.orders for select using (public.is_admin());
create policy "orders admin update" on public.orders for update
  using (public.is_admin()) with check (public.is_admin());

-- Customers may rate their own order
drop policy if exists "orders customer rate" on public.orders;
create policy "orders customer rate" on public.orders for update
  using (lower(user_email) = lower(auth.email()))
  with check (lower(user_email) = lower(auth.email()));

-- 5. Live updates (so changes show instantly on customers' phones)
do $$ begin
  begin alter publication supabase_realtime add table public.products; exception when others then null; end;
  begin alter publication supabase_realtime add table public.reviews;  exception when others then null; end;
  begin alter publication supabase_realtime add table public.orders;   exception when others then null; end;
end $$;

-- 6. Starter menu (only inserted if the table is empty)
insert into public.products (category,name,description,base_price,badge,emoji,sort)
select * from (values
  ('chicken','Classic Chicken Patty','Seasoned minced chicken in a golden flaky pastry',3.50,'Bestseller','🐔',1),
  ('chicken','Spicy Chicken Patty','Fiery blend of spices with tender chicken mince',3.75,'Hot 🌶️','🌶️',2),
  ('chicken','Herb & Garlic Chicken','Fresh herbs, roasted garlic, and succulent chicken',3.90,'New','🌿',3),
  ('mutton','Classic Mutton Patty','Traditional Irish-spiced slow-cooked mutton',4.20,'Premium','🐑',4),
  ('mutton','Peppered Mutton Patty','Bold black pepper & mutton in buttery pastry',4.50,'Rich','🥩',5),
  ('veg','Garden Veg Patty','Mixed seasonal vegetables with herbs & cheese',3.00,'Vegan','🥦',6),
  ('veg','Spiced Potato Patty','Creamy potato, cumin & coriander in crisp pastry',3.00,'Popular','🥔',7),
  ('veg','Mushroom & Onion Patty','Earthy mushrooms & caramelised onions, indulgent',3.20,'Indulgent','🍄',8)
) as v(category,name,description,base_price,badge,emoji,sort)
where not exists (select 1 from public.products);


-- ============================================================
-- V5: shop settings + promo codes (editable from the admin panel)
-- ============================================================
create table if not exists public.settings (
  key text primary key,
  value jsonb not null default '{}'::jsonb,
  updated_at timestamptz default now()
);
alter table public.settings enable row level security;
drop policy if exists "settings read" on public.settings;
drop policy if exists "settings admin write" on public.settings;
create policy "settings read" on public.settings for select using (true);
create policy "settings admin write" on public.settings for all
  using (public.is_admin()) with check (public.is_admin());

create table if not exists public.promos (
  code text primary key,
  type text not null default 'percent',     -- 'percent' or 'fixed'
  value numeric(8,2) not null default 0,
  label text default '',
  min_order numeric(8,2) not null default 0,
  active boolean not null default true,
  created_at timestamptz default now()
);
alter table public.promos enable row level security;
drop policy if exists "promos read" on public.promos;
drop policy if exists "promos admin write" on public.promos;
create policy "promos read" on public.promos for select using (true);
create policy "promos admin write" on public.promos for all
  using (public.is_admin()) with check (public.is_admin());

do $$ begin
  begin alter publication supabase_realtime add table public.settings; exception when others then null; end;
  begin alter publication supabase_realtime add table public.promos;   exception when others then null; end;
end $$;

insert into public.promos (code,type,value,label,min_order)
select * from (values
  ('FRESH10','percent',10,'10% off',0),
  ('WELCOME','fixed',2,'€2 off',0),
  ('IRELAND','percent',15,'15% off',0)
) as v(code,type,value,label,min_order)
where not exists (select 1 from public.promos);


-- ============================================================
-- V7: ingredients + allergy info shown in the customise sheet
-- ============================================================
alter table public.products add column if not exists ingredients text default '';
alter table public.products add column if not exists allergens text default '';

-- Starter ingredient lists (edit anytime in Admin -> Products). Allergy info is left for you to fill in.
update public.products set ingredients = case name
  when 'Classic Chicken Patty' then 'Chicken mince, onion, garlic, spices, pastry'
  when 'Spicy Chicken Patty' then 'Chicken mince, chilli, onion, garlic, spices, pastry'
  when 'Herb & Garlic Chicken' then 'Chicken, fresh herbs, roasted garlic, pastry'
  when 'Classic Mutton Patty' then 'Slow-cooked mutton, onion, spices, pastry'
  when 'Peppered Mutton Patty' then 'Mutton, black pepper, onion, butter, pastry'
  when 'Garden Veg Patty' then 'Seasonal vegetables, herbs, cheese, pastry'
  when 'Spiced Potato Patty' then 'Potato, cumin, coriander, onion, pastry'
  when 'Mushroom & Onion Patty' then 'Mushrooms, caramelised onion, herbs, pastry'
  else ingredients end
where coalesce(ingredients,'') = '';


-- ============================================================
-- V8: order tracking (accept with a time, live status for customers)
-- ============================================================
alter table public.orders add column if not exists eta_minutes int;
alter table public.orders add column if not exists eta_at timestamptz;
alter table public.orders add column if not exists status_note text;

-- Lets ANY customer (even guests) check one order's status by its number.
-- It only returns status and time, never names, phones or addresses.
create or replace function public.track_order(p_order text)
returns table(order_number text, status text, eta_minutes int, eta_at timestamptz, created_at timestamptz)
language sql stable security definer set search_path = public as $$
  select o.order_number::text, o.status::text, o.eta_minutes, o.eta_at, o.created_at::timestamptz
  from public.orders o
  where upper(o.order_number::text) = upper(trim(p_order))
  order by o.created_at desc
  limit 1;
$$;
grant execute on function public.track_order(text) to anon, authenticated;


-- ============================================================
-- V9: simple order numbers (FH-21112026-05), paid flag, scheduled orders,
--     customer cancel, daily limit
-- ============================================================
alter table public.orders add column if not exists paid boolean default false;
alter table public.orders add column if not exists scheduled_for timestamptz;

create table if not exists public.order_counters (
  day text primary key,
  n int not null default 0
);
alter table public.order_counters enable row level security;   -- no policies: only the function below can use it

create or replace function public.next_order_no() returns text
language plpgsql security definer set search_path = public as $$
declare d text := to_char(now() at time zone 'Europe/Dublin', 'DDMMYYYY'); k int;
begin
  insert into public.order_counters(day, n) values (d, 1)
  on conflict (day) do update set n = public.order_counters.n + 1
  returning n into k;
  return 'FH-' || d || '-' || lpad(k::text, 2, '0');
end $$;
grant execute on function public.next_order_no() to anon, authenticated;

drop function if exists public.track_order(text);
create function public.track_order(p_order text)
returns table(order_number text, status text, eta_minutes int, eta_at timestamptz, created_at timestamptz, paid boolean, scheduled_for timestamptz)
language sql stable security definer set search_path = public as $$
  select o.order_number::text, o.status::text, o.eta_minutes, o.eta_at, o.created_at::timestamptz, coalesce(o.paid,false), o.scheduled_for
  from public.orders o
  where upper(o.order_number::text) = upper(trim(p_order))
  order by o.created_at desc
  limit 1;
$$;
grant execute on function public.track_order(text) to anon, authenticated;

-- A customer may cancel only while the order is still "Received" (not accepted yet)
create or replace function public.cancel_order(p_order text) returns boolean
language plpgsql security definer set search_path = public as $$
begin
  update public.orders set status = 'Cancelled'
  where upper(order_number::text) = upper(trim(p_order)) and status in ('Received','Pending');
  return found;
end $$;
grant execute on function public.cancel_order(text) to anon, authenticated;

-- How many orders were placed today (used for the daily limit)
create or replace function public.orders_today() returns int
language sql stable security definer set search_path = public as $$
  select count(*)::int from public.orders
  where (created_at at time zone 'Europe/Dublin')::date = (now() at time zone 'Europe/Dublin')::date
    and status <> 'Cancelled';
$$;
grant execute on function public.orders_today() to anon, authenticated;
-- ============================================================
-- V10: new menu items (safe to run more than once)
-- Paste into Supabase > SQL Editor > Run
-- ============================================================
insert into public.products (category,name,description,base_price,badge,emoji,ingredients,allergens,sort)
select v.* from (values
  ('mains','Garlic Rice with Roast Chicken','Fragrant garlic butter rice with a juicy roast chicken quarter',8.99,'New','🍗','Basmati rice, garlic, butter, roast chicken, herbs, spices','Milk',9),
  ('mains','Butter Chicken','Tender chicken in a creamy, mildly spiced tomato and butter sauce',8.99,'Popular','🍛','Chicken, tomato, butter, cream, ginger, garlic, spices','Milk',10),
  ('mains','Roasted Chicken','Slow-roasted, crisp-skinned chicken with herbs and spices',3.50,'','🍗','Chicken, herbs, garlic, spices','',11),
  ('mains','Sindhi Biryani Chicken','Layered aromatic rice and spiced chicken, Sindhi style',8.99,'Chef special','🍚','Basmati rice, chicken, yoghurt, potato, mint, spices','Milk',12),
  ('dessert','Kashmiri Firni','Silky saffron and cardamom rice pudding, served chilled (per box)',2.99,'Per box','🍮','Milk, rice, sugar, cardamom, saffron, almonds, pistachio','Milk, tree nuts',13)
) as v(category,name,description,base_price,badge,emoji,ingredients,allergens,sort)
where not exists (select 1 from public.products p where p.name = v.name);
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
