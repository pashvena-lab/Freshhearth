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
