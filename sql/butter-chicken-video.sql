-- Optional: pin the butter chicken pour video to the product in the database.
-- The site already uses this video for Butter Chicken automatically (when it has no photo or other video),
-- so this is only needed if you want the link stored in Supabase.
update public.products set video_url = 'videos/butter-chicken-pour.mp4'
where name = 'Butter Chicken' and (video_url is null or video_url = '');
