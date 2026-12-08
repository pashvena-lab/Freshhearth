# FreshHearth

Mobile-first ordering site for FreshHearth (freshhearth.ie): patties, mains and desserts, with cash on delivery or Revolut, WhatsApp order alerts, live order tracking and an owner dashboard.

- `site/` – the website that Netlify publishes (`index.html` customer app, `admin.html` owner dashboard, PWA files, `videos/`)
- `sql/` – Supabase SQL. `setup.sql` is the full setup; `add-new-dishes.sql` and `add-video-support.sql` are the newest additions (safe to run more than once)
- `netlify.toml` – tells Netlify to publish the `site` folder

Deploy: Netlify > Site configuration > Build & deploy > Link repository, publish directory `site`, no build command.
