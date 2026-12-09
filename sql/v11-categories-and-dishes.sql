-- FreshHearth v11 — run once in Supabase -> SQL Editor -> Run (safe to run again)

-- 1) columns for Half/Full prices and product details
alter table public.products add column if not exists price_half numeric;
alter table public.products add column if not exists price_full numeric;
alter table public.products add column if not exists ingredients text;
alter table public.products add column if not exists allergens text;
alter table public.products add column if not exists video_url text;

-- 2) only two categories now: move everything in Mutton to Chicken
update public.products set category = 'chicken' where category = 'mutton';

-- 3) the other new dishes (Butter chicken is not added: you already published it).
--    Full-portion prices only; edit any dish in admin to add a Half price.
insert into public.products (category,name,description,base_price,price_full,badge,emoji,ingredients,allergens,sort)
select v.* from (values
  ('chicken','Garlic Rice with Roast Chicken','Fragrant garlic butter rice with a juicy roast chicken quarter',8.99,8.99,'New','🍗','Basmati rice, garlic, butter, roast chicken, herbs, spices','Milk',9),
  ('chicken','Roasted Chicken','Slow-roasted, crisp-skinned chicken with herbs and spices',3.50,3.50,'','🍗','Chicken, herbs, garlic, spices','',11),
  ('chicken','Sindhi Biryani Chicken','Layered aromatic rice and spiced chicken, Sindhi style',8.99,8.99,'Chef special','🍚','Basmati rice, chicken, yoghurt, potato, mint, spices','Milk',12),
  ('veg','Kashmiri Firni','Silky saffron and cardamom rice pudding, served chilled (per box)',2.99,2.99,'Per box','🍮','Milk, rice, sugar, cardamom, saffron, almonds, pistachio','Milk, tree nuts',13)
) as v(category,name,description,base_price,price_full,badge,emoji,ingredients,allergens,sort)
where not exists (select 1 from public.products p where lower(p.name) = lower(v.name));

notify pgrst, 'reload schema';
