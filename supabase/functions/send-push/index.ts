// FreshHearth: send a push notification to every subscribed phone.
// Called from the admin panel (Offers & notifications). Only admins can use it.
// Secrets needed (Supabase -> Edge Functions -> Secrets): VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY, VAPID_SUBJECT
import webpush from "npm:web-push@3.6.7";
import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (b: unknown, status = 200) =>
  new Response(JSON.stringify(b), { status, headers: { ...cors, "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Use POST" }, 405);
  try {
    const url = Deno.env.get("SUPABASE_URL")!;
    const anon = Deno.env.get("SUPABASE_ANON_KEY")!;
    const service = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const pub = Deno.env.get("VAPID_PUBLIC_KEY"), priv = Deno.env.get("VAPID_PRIVATE_KEY");
    if (!pub || !priv) return json({ error: "VAPID keys are missing in Edge Function secrets" }, 500);

    // Only admins may send
    const asUser = createClient(url, anon, { global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } } });
    const { data: isAdmin, error: adminErr } = await asUser.rpc("is_admin");
    if (adminErr || isAdmin !== true) return json({ error: "Admins only" }, 403);

    const { title, body, url: link } = await req.json().catch(() => ({}));
    const t = String(title ?? "").trim().slice(0, 80), b = String(body ?? "").trim().slice(0, 240);
    if (!t || !b) return json({ error: "Title and message are required" }, 400);
    const path = typeof link === "string" && link.startsWith("/") ? link.slice(0, 200) : "/";

    webpush.setVapidDetails(Deno.env.get("VAPID_SUBJECT") || "mailto:freshhearth2026@gmail.com", pub, priv);
    const db = createClient(url, service);
    const { data: subs, error } = await db.from("push_subs").select("endpoint,p256dh,auth");
    if (error) return json({ error: error.message }, 500);

    const payload = JSON.stringify({ title: t, body: b, url: path });
    let sent = 0, removed = 0, failed = 0;
    const list = subs ?? [];
    for (let i = 0; i < list.length; i += 50) {
      await Promise.all(list.slice(i, i + 50).map(async (s) => {
        try {
          await webpush.sendNotification({ endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } }, payload, { TTL: 86400, urgency: "normal" });
          sent++;
        } catch (e) {
          const code = (e as { statusCode?: number }).statusCode;
          if (code === 404 || code === 410) { await db.from("push_subs").delete().eq("endpoint", s.endpoint); removed++; }
          else failed++;
        }
      }));
    }
    return json({ sent, removed, failed, total: list.length });
  } catch (e) {
    return json({ error: String((e as Error)?.message ?? e) }, 500);
  }
});
