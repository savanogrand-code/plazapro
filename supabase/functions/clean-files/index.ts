// Plaza · clean-files
//
// Removes the files of deleted accounts. The database lists them in
// public.files_to_remove (plaza_v2/supabase/app_201.sql) and calls this
// function; a file that can't be removed stays listed and is tried again at night.
//
// Only the database may call it. It takes nothing from the request, so the
// caller can't choose what is removed.
//
// Secrets: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY (or APP_SERVICE_ROLE_KEY).
// Optional, for post photos on Cloudinary: CLOUDINARY_CLOUD_NAME,
// CLOUDINARY_API_KEY, CLOUDINARY_API_SECRET. Without them those photos stay listed.

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const SERVICE_KEY = Deno.env.get("APP_SERVICE_ROLE_KEY") || Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
const admin = createClient(Deno.env.get("SUPABASE_URL") || "https://api.plazapro.shop", SERVICE_KEY, { auth: { persistSession: false } });
const CLOUD = Deno.env.get("CLOUDINARY_CLOUD_NAME"), API_KEY = Deno.env.get("CLOUDINARY_API_KEY"), API_SECRET = Deno.env.get("CLOUDINARY_API_SECRET");
const json = (b: unknown, status = 200) => new Response(JSON.stringify(b), { status, headers: { "Content-Type": "application/json" } });

async function fromServer(bearer: string) {
  if (!bearer) return false;
  if ([Deno.env.get("APP_SERVICE_ROLE_KEY"), Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")].some((k) => !!k && k === bearer)) return true;
  const { data } = await admin.from("platform_secrets").select("value").eq("key", "service_role_key").maybeSingle();
  return !!data?.value && data.value === bearer;
}

/** plaza/marketplace/123 from a Cloudinary link in our own account, or null. */
export function publicId(link: string, cloud: string): string | null {
  const m = /^https:\/\/res\.cloudinary\.com\/([\w-]+)\/image\/upload\/(?:.*\/)?(plaza\/(?:marketplace|listings|roommates|events|services|food)\/[^/?#]+)$/.exec(link);
  return m && m[1] === cloud ? decodeURIComponent(m[2]).replace(/\.\w+$/, "") : null;
}

async function removePhoto(link: string): Promise<boolean> {
  const id = publicId(link, CLOUD!);
  if (!id) return false;
  const timestamp = String(Math.floor(Date.now() / 1000));
  const hash = await crypto.subtle.digest("SHA-1", new TextEncoder().encode(`invalidate=true&public_id=${id}&timestamp=${timestamp}${API_SECRET}`));
  const signature = [...new Uint8Array(hash)].map((b) => b.toString(16).padStart(2, "0")).join("");
  const res = await fetch(`https://api.cloudinary.com/v1_1/${CLOUD}/image/destroy`, { method: "POST", body: new URLSearchParams({ public_id: id, invalidate: "true", timestamp, api_key: API_KEY!, signature }) });
  const result = (await res.json().catch(() => ({}))).result;
  return res.ok && (result === "ok" || result === "not found");
}

serve(async (req) => {
  try {
    if (!(await fromServer((req.headers.get("Authorization") || "").replace(/^Bearer\s+/i, "").trim()))) return json({ error: "Forbidden" }, 403);
    const { data: rows, error } = await admin.from("files_to_remove").select("id, bucket, path, tries").lt("tries", 10).order("id").limit(500);
    if (error) return json({ error: error.message }, 500);
    const photos = !!(CLOUD && API_KEY && API_SECRET);
    const done: number[] = [], failed: { id: number; tries: number }[] = [];
    const buckets = new Map<string, typeof rows>();
    for (const r of rows ?? []) {
      if (r.bucket !== "cloudinary") buckets.set(r.bucket, [...(buckets.get(r.bucket) ?? []), r]);
      else if (photos) (await removePhoto(r.path).catch(() => false)) ? done.push(r.id) : failed.push(r);
    }
    for (const [bucket, files] of buckets) {
      const { error: e } = await admin.storage.from(bucket).remove(files!.map((f) => f.path)); // a file that's already gone is no error
      if (e) failed.push(...files!); else done.push(...files!.map((f) => f.id));
    }
    if (done.length) await admin.from("files_to_remove").delete().in("id", done);
    for (const f of failed) await admin.from("files_to_remove").update({ tries: f.tries + 1 }).eq("id", f.id);
    return json({ removed: done.length, failed: failed.length });
  } catch (err) {
    console.error("clean-files error:", err);
    return json({ error: "Something went wrong" }, 500);
  }
});
