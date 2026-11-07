// ==============================================================================
// PLAZA FULAFIA — SUPABASE EDGE FUNCTION: broadcast-launch
// Authenticated Admin Broadcast Engine for Launch Day (Nov 9, 2026)
// Sends SMS / WhatsApp alerts to verified campus waitlist entries.
// Requires: TERMII_API_KEY, SUPABASE_SERVICE_ROLE_KEY
// ==============================================================================

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";

const TERMII_API_KEY = Deno.env.get("TERMII_API_KEY");
const SUPABASE_URL = Deno.env.get("SUPABASE_URL");
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
const BASE_URL = "https://api.ng.termii.com/api";
const DEFAULT_SENDER = Deno.env.get("TERMII_DEFAULT_SENDER_ID") || "OE Alert";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

function formatNigerianPhone(phone: string): string {
  let cleaned = phone.replace(/[^0-9]/g, "");
  if (cleaned.startsWith("0") && cleaned.length === 11) {
    return "234" + cleaned.slice(1);
  }
  if (cleaned.startsWith("234") && cleaned.length === 13) {
    return cleaned;
  }
  return cleaned;
}

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (!TERMII_API_KEY || !SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
    return new Response(
      JSON.stringify({ error: "Server configuration error: missing required environment secrets." }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(JSON.stringify({ error: "Missing authorization header" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Verify admin role
    const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
    const userClient = createClient(SUPABASE_URL, Deno.env.get("SUPABASE_ANON_KEY") || "", {
      global: { headers: { Authorization: authHeader } },
    });

    const { data: { user }, error: userError } = await userClient.auth.getUser();
    if (userError || !user) {
      return new Response(JSON.stringify({ error: "Unauthorized user" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // Check if user is staff (admin or super_admin)
    const { data: profile } = await supabase
      .from("profiles")
      .select("role")
      .eq("id", user.id)
      .single();

    if (!profile || (profile.role !== "admin" && profile.role !== "super_admin")) {
      return new Response(JSON.stringify({ error: "Forbidden: Admin privileges required" }), {
        status: 403,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { limit = 50, dryRun = true } = await req.json().catch(() => ({}));

    // Fetch unnotified waitlist entries
    const { data: entries, error: fetchError } = await supabase
      .from("campus_waitlist")
      .select("id, full_name, phone_number, ticket_number")
      .eq("is_notified", false)
      .limit(limit);

    if (fetchError) {
      return new Response(JSON.stringify({ error: fetchError.message }), {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const results = [];

    for (const entry of entries || []) {
      const phone = formatNigerianPhone(entry.phone_number);
      const firstName = entry.full_name.split(" ")[0];
      const smsText = `⚡ Plaza FULAFIA is LIVE! Welcome ${firstName}. Your VIP Pioneer Pass (${entry.ticket_number}) is active with 0% marketplace fees for life. Tap to enter: https://app.plazapro.shop`;

      if (dryRun) {
        results.push({ id: entry.id, phone, status: "simulated_success" });
      } else {
        try {
          const res = await fetch(`${BASE_URL}/sms/send`, {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({
              to: phone,
              from: DEFAULT_SENDER,
              sms: smsText,
              type: "plain",
              channel: "generic",
              api_key: TERMII_API_KEY,
            }),
          });
          const json = await res.json();

          // Mark notified in database
          if (res.ok) {
            await supabase
              .from("campus_waitlist")
              .update({ is_notified: true, notified_at: new Date().toISOString() })
              .eq("id", entry.id);
          }
          results.push({ id: entry.id, phone, termiiResponse: json });
        } catch (sendErr) {
          results.push({ id: entry.id, phone, error: String(sendErr) });
        }
      }
    }

    return new Response(
      JSON.stringify({
        processedCount: results.length,
        dryRun,
        results,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
