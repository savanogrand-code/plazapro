// Plaza · send-push
//
// Every notification is a row in public.notifications. A database trigger
// (plaza_v2/supabase/push.sql) calls this function with action "deliver" for
// each new row, and the push goes out to all of the user's devices through
// FCM HTTP v1. ("Legacy" FCM, fcm.googleapis.com/fcm/send, was shut down by
// Google in 2024; the old version of this function used it.)
//
// Actions
//   deliver   { notification_id }              service role only (DB trigger)
//   send      { recipient_id, title, body, … } service role or staff
//   broadcast { title, body, segment?, … }     service role or staff
//
// Secrets: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY (or APP_SERVICE_ROLE_KEY),
//          FCM_SERVICE_ACCOUNT (the whole service-account JSON from Firebase
//          console → Project settings → Service accounts → Generate key).

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || "https://api.plazapro.shop";
const SERVICE_KEY = Deno.env.get("APP_SERVICE_ROLE_KEY") || Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
const FCM_SA_RAW = Deno.env.get("FCM_SERVICE_ACCOUNT");

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (b: unknown, status = 200) =>
  new Response(JSON.stringify(b), { status, headers: { ...cors, "Content-Type": "application/json" } });

const admin = createClient(SUPABASE_URL, SERVICE_KEY, { auth: { persistSession: false } });

// ── FCM HTTP v1 auth (service-account JWT → OAuth access token, cached) ──
type ServiceAccount = { client_email: string; private_key: string; project_id: string };
const sa: ServiceAccount | null = (() => {
  try { return FCM_SA_RAW ? JSON.parse(FCM_SA_RAW) : null; } catch { return null; }
})();
let cachedToken: { value: string; exp: number } | null = null;

const b64url = (data: ArrayBuffer | string) => {
  const bytes = typeof data === "string" ? new TextEncoder().encode(data) : new Uint8Array(data);
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

async function accessToken(): Promise<string> {
  if (!sa) throw new Error("FCM_SERVICE_ACCOUNT is not set");
  const now = Math.floor(Date.now() / 1000);
  if (cachedToken && cachedToken.exp - 60 > now) return cachedToken.value;

  const header = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const claims = b64url(JSON.stringify({
    iss: sa.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  }));
  const pem = sa.private_key.replace(/-----[^-]+-----/g, "").replace(/\s+/g, "");
  const der = Uint8Array.from(atob(pem), (c) => c.charCodeAt(0));
  const key = await crypto.subtle.importKey("pkcs8", der, { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" }, false, ["sign"]);
  const sig = await crypto.subtle.sign("RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(`${header}.${claims}`));
  const assertion = `${header}.${claims}.${b64url(sig)}`;

  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({ grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer", assertion }),
  });
  const t = await res.json();
  if (!res.ok) throw new Error(`Google OAuth failed: ${t.error_description || t.error}`);
  cachedToken = { value: t.access_token, exp: now + (t.expires_in ?? 3600) };
  return cachedToken.value;
}

type Notif = { id: string; user_id: string; title: string; body: string; type: string; data: Record<string, unknown> };

/** Push one notification row to every device of its user. */
async function deliver(n: Notif) {
  const { data: profile } = await admin.from("profiles").select("fcm_token, notifications_enabled").eq("id", n.user_id).maybeSingle();
  if (profile?.notifications_enabled === false) return { sent: 0, skipped: "disabled" };

  const { data: rows } = await admin.from("push_tokens").select("token").eq("user_id", n.user_id);
  const tokens = new Set<string>((rows ?? []).map((r: { token: string }) => r.token));
  if (profile?.fcm_token) tokens.add(profile.fcm_token); // v1 app stores one token here
  if (tokens.size === 0) return { sent: 0, skipped: "no_devices" };
  if (!sa) return { sent: 0, skipped: "fcm_not_configured" };

  const auth = await accessToken();
  // FCM data values must be strings.
  const data: Record<string, string> = { notification_id: n.id, type: n.type };
  for (const [k, v] of Object.entries(n.data ?? {})) data[k] = typeof v === "string" ? v : JSON.stringify(v);

  let sent = 0;
  const dead: string[] = [];
  await Promise.all([...tokens].map(async (token) => {
    const res = await fetch(`https://fcm.googleapis.com/v1/projects/${sa.project_id}/messages:send`, {
      method: "POST",
      headers: { Authorization: `Bearer ${auth}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        message: {
          token,
          notification: { title: n.title, body: n.body },
          data,
          android: { priority: "high", notification: { channel_id: "plaza_default", sound: "default", tag: n.type === "chat" ? String(n.data?.conversation_id ?? n.id) : undefined } },
          apns: { payload: { aps: { sound: "default" } } },
          webpush: { fcm_options: data.route ? { link: `https://app.plazapro.shop${data.route}` } : undefined },
        },
      }),
    });
    if (res.ok) { sent++; return; }
    const err = await res.json().catch(() => ({}));
    const code = err?.error?.details?.find?.((d: { errorCode?: string }) => d.errorCode)?.errorCode ?? err?.error?.status;
    if (res.status === 404 || code === "UNREGISTERED" || code === "INVALID_ARGUMENT") dead.push(token);
    else console.error("FCM send failed", res.status, code);
  }));

  if (dead.length) {
    await admin.from("push_tokens").delete().in("token", dead);
    await admin.from("profiles").update({ fcm_token: null }).eq("id", n.user_id).in("fcm_token", dead);
  }
  return { sent, removed: dead.length };
}

/** The database signs its calls with the key in platform_secrets, which can differ from this container's own. */
async function fromServer(bearer: string) {
  if (!bearer) return false;
  if ([Deno.env.get("APP_SERVICE_ROLE_KEY"), Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")].some((k) => !!k && k === bearer)) return true;
  const { data } = await admin.from("platform_secrets").select("value").eq("key", "service_role_key").maybeSingle();
  return !!data?.value && data.value === bearer;
}

async function isStaff(userId: string) {
  const { data } = await admin.from("profiles").select("role, is_admin").eq("id", userId).maybeSingle();
  return !!data && (data.is_admin === true || ["admin", "super_admin", "moderator"].includes(data.role));
}

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  try {
    const bearer = (req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "").trim();
    const isService = await fromServer(bearer);
    let callerId: string | null = null;
    if (!isService && bearer) {
      const { data } = await admin.auth.getUser(bearer);
      callerId = data.user?.id ?? null;
    }

    const body = await req.json();
    const action = body.action || "send";

    if (action === "deliver") {
      if (!isService) return json({ error: "Forbidden" }, 403);
      const { data: n } = await admin.from("notifications").select("*").eq("id", body.notification_id).maybeSingle();
      if (!n) return json({ error: "Notification not found" }, 404);
      return json({ success: true, ...(await deliver(n as Notif)) });
    }

    // Anything that writes to someone else's inbox needs the service role or staff.
    if (!isService && !(callerId && (await isStaff(callerId)))) {
      return json({ error: "Forbidden: staff or service role required." }, 403);
    }

    if (action === "send") {
      const { recipient_id, title, body: text, type, data } = body;
      if (!recipient_id || !title || !text) return json({ error: "Missing recipient_id, title, or body." }, 400);
      const { data: n, error } = await admin.from("notifications")
        .insert({ user_id: recipient_id, title, body: text, type: type || "general", data: data || {} })
        .select().single();
      if (error) return json({ error: error.message }, 500);
      return json({ success: true, notification: n }); // the DB trigger pushes it
    }

    if (action === "broadcast") {
      const { title, body: text, segment, type, data } = body;
      if (!title || !text) return json({ error: "Missing broadcast title or body." }, 400);
      let q = admin.from("profiles").select("id").neq("notifications_enabled", false);
      if (segment === "students") q = q.or("role.eq.student,role.eq.user");
      else if (segment === "landlords") q = q.or("role.eq.landlord,role.eq.vendor,role.eq.agent");
      else if (segment === "verified") q = q.eq("is_verified", true);
      const { data: people, error } = await q;
      if (error) return json({ error: "Could not fetch recipients." }, 500);
      const rows = (people ?? []).map((p: { id: string }) => ({ user_id: p.id, title, body: text, type: type || "system", data: data || {} }));
      for (let i = 0; i < rows.length; i += 500) {
        const { error: e } = await admin.from("notifications").insert(rows.slice(i, i + 500));
        if (e) console.error("broadcast insert failed", e);
      }
      return json({ success: true, recipient_count: rows.length });
    }

    return json({ error: `Unsupported action: ${action}` }, 400);
  } catch (err) {
    console.error("send-push error:", err);
    return json({ error: err instanceof Error ? err.message : String(err) }, 500);
  }
});
