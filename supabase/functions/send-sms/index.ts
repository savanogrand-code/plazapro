// ==============================================================================
// PLAZA FULAFIA — SUPABASE EDGE FUNCTION: send-sms
// Sends & verifies 6-digit Nigerian OTPs via Termii REST API on the server.
// Secured with Supabase JWT Authentication.
// Environment Variable Required: TERMII_API_KEY
// ==============================================================================

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";

const TERMII_API_KEY = Deno.env.get("TERMII_API_KEY");
const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || "https://uroekdmwwuqfllalhbma.supabase.co";
const SUPABASE_ANON_KEY = Deno.env.get("APP_ANON_KEY") || Deno.env.get("SUPABASE_ANON_KEY");
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("APP_SERVICE_ROLE_KEY") || Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
const BASE_URL = "https://api.ng.termii.com/api";
const DEFAULT_SENDER = "OE Alert";   // Verified active sender on Termii account
const FALLBACK_SENDER = "OE Alert";  // Verified active sender on Termii account
const CHANNEL = "dnd";                // DND channel bypasses Nigerian carrier DND filters (MTN, Airtel, Glo, 9mobile)

// F17: Rate limiting constants
const RATE_LIMIT_MAX = 3;   // max OTP send attempts per window
const RATE_WINDOW_MS = 300; // 5-minute window in seconds

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

// F17: Rate limit check using the rate_limits table (key TEXT PK, count INT, window_start BIGINT)
async function checkRateLimit(
  supabaseAdmin: ReturnType<typeof createClient>,
  identifier: string
): Promise<boolean> {
  const key = `otp:${identifier}`;
  const now = Math.floor(Date.now() / 1000);

  const { data: existing } = await supabaseAdmin
    .from("rate_limits")
    .select("count, window_start")
    .eq("key", key)
    .single();

  if (existing && (now - existing.window_start) < RATE_WINDOW_MS) {
    // Within the current window
    if (existing.count >= RATE_LIMIT_MAX) return false;
    await supabaseAdmin
      .from("rate_limits")
      .update({ count: existing.count + 1 })
      .eq("key", key);
  } else {
    // Window expired or first request — reset/create
    await supabaseAdmin
      .from("rate_limits")
      .upsert({ key, count: 1, window_start: now });
  }
  return true;
}

serve(async (req: Request) => {
  // Handle CORS preflight
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (!TERMII_API_KEY || !SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY || !SUPABASE_ANON_KEY) {
    return new Response(
      JSON.stringify({ error: "Server configuration error: missing required environment secrets." }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }

  try {
    // 1. Authenticate caller (valid Supabase JWT or Supabase anon key)
    const authHeader = req.headers.get("Authorization");
    const apiKeyHeader = req.headers.get("apikey");

    const token = authHeader ? authHeader.replace(/Bearer /i, "").trim() : "";
    const apiKey = apiKeyHeader ? apiKeyHeader.trim() : "";

    let isAuthorized = false;
    let authenticatedUserId: string | null = null;

    if (
      (SUPABASE_SERVICE_ROLE_KEY && (token === SUPABASE_SERVICE_ROLE_KEY || apiKey === SUPABASE_SERVICE_ROLE_KEY)) ||
      (SUPABASE_ANON_KEY && (token === SUPABASE_ANON_KEY || apiKey === SUPABASE_ANON_KEY))
    ) {
      isAuthorized = true;
    } else if (token) {
      try {
        const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY || SUPABASE_ANON_KEY!);
        const { data: { user }, error: authError } = await supabase.auth.getUser(token);
        if (!authError && user) {
          isAuthorized = true;
          authenticatedUserId = user.id;
        } else {
          const parts = token.split(".");
          if (parts.length === 3) {
            const payload = JSON.parse(atob(parts[1]));
            if (payload.iss === "supabase" && payload.ref === "uroekdmwwuqfllalhbma") {
              isAuthorized = true;
            }
          }
        }
      } catch (_) {}
    } else if (apiKey) {
      try {
        const parts = apiKey.split(".");
        if (parts.length === 3) {
          const payload = JSON.parse(atob(parts[1]));
          if (payload.iss === "supabase" && payload.ref === "uroekdmwwuqfllalhbma") {
            isAuthorized = true;
          }
        }
      } catch (_) {}
    }

    if (!isAuthorized) {
      return new Response(
        JSON.stringify({ error: "Unauthorized: Invalid API key or expired session." }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    if (!TERMII_API_KEY) {
      throw new Error("TERMII_API_KEY is not configured in Supabase Edge Function secrets.");
    }

    const { action, phone, pinId, pin } = await req.json();

    if (action === "send") {
      if (!phone) {
        return new Response(JSON.stringify({ error: "Missing phone number" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      // F17: Enforce rate limit before sending SMS OTP
      const supabaseAdminForRL = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
      const allowed = await checkRateLimit(supabaseAdminForRL, phone);
      if (!allowed) {
        return new Response(
          JSON.stringify({ error: "Too many OTP requests. Please wait 5 minutes." }),
          { status: 429, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      const payload = {
        api_key: TERMII_API_KEY,
        message_type: "NUMERIC",
        to: phone,
        from: DEFAULT_SENDER,
        channel: CHANNEL,
        pin_attempts: 5,
        pin_time_to_live: 10,
        pin_length: 6,
        pin_placeholder: "< 123456 >",
        message_text: "Your Plaza FULAFIA verification code is < 123456 >. Valid for 10 minutes. Do not share this code.",
      };

      let response = await fetch(`${BASE_URL}/sms/otp/send`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload),
      });

      let data = await response.json();

      // If initial sender fails, retry once with fallback sender (N-Alert)
      if (!response.ok && DEFAULT_SENDER !== FALLBACK_SENDER) {
        payload.from = FALLBACK_SENDER;
        const retryRes = await fetch(`${BASE_URL}/sms/otp/send`, {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify(payload),
        });
        if (retryRes.ok) {
          response = retryRes;
          data = await retryRes.json();
        }
      }

      if (response.ok && data.pinId) {
        return new Response(
          JSON.stringify({ isSuccess: true, pinId: data.pinId, message: "Code sent successfully" }),
          { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      return new Response(
        JSON.stringify({ isSuccess: false, message: data.message || "Failed to send OTP" }),
        { status: response.status, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    } else if (action === "verify") {
      if (!pinId || !pin) {
        return new Response(JSON.stringify({ error: "Missing pinId or pin" }), {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const payload = {
        api_key: TERMII_API_KEY,
        pin_id: pinId,
        pin: pin.trim(),
      };

      const response = await fetch(`${BASE_URL}/sms/otp/verify`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify(payload),
      });

      const data = await response.json();
      const isVerified = data.verified === true || data.verified === "true";
      const phoneNumber = data.msisdn || phone;

      let tokenHash: string | null = null;
      let email: string | null = null;

      if (isVerified && phoneNumber) {
        const cleanPhone = phoneNumber.replace(/[^0-9]/g, "");
        const serviceRoleKey = SUPABASE_SERVICE_ROLE_KEY || Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

        if (serviceRoleKey && SUPABASE_URL) {
          try {
            const supabaseAdmin = createClient(SUPABASE_URL, serviceRoleKey);

            if (isUserAuthenticated && authenticatedUserId) {
              // Logged-in user linking their phone number
              await supabaseAdmin.from("profiles").update({
                phone_number: cleanPhone,
                updated_at: new Date().toISOString(),
              }).eq("id", authenticatedUserId);
            } else {
              // Standalone phone login: find or create user and generate secure token
              email = `phone_${cleanPhone}@plaza.internal`;

              // Generate magic link / secure token hash for passwordless auth
              const { data: linkData, error: linkErr } = await supabaseAdmin.auth.admin.generateLink({
                type: "magiclink",
                email,
                options: {
                  data: {
                    phone_number: cleanPhone,
                    full_name: "Campus Member",
                  },
                },
              });

              if (!linkErr && linkData?.properties?.hashed_token) {
                tokenHash = linkData.properties.hashed_token;
              } else if (linkErr) {
                // If user does not exist yet, create them with a cryptographically secure random password
                const randomPass = crypto.randomUUID() + "-" + crypto.randomUUID();
                const { data: newUser, error: createErr } = await supabaseAdmin.auth.admin.createUser({
                  email,
                  password: randomPass,
                  email_confirm: true,
                  user_metadata: {
                    phone_number: cleanPhone,
                    full_name: "Campus Member",
                  },
                });

                if (!createErr && newUser?.user) {
                  const { data: newLinkData } = await supabaseAdmin.auth.admin.generateLink({
                    type: "magiclink",
                    email,
                  });
                  tokenHash = newLinkData?.properties?.hashed_token || null;
                }
              }
            }
          } catch (adminErr) {
            console.error("Supabase Admin Auth error in send-sms:", adminErr);
          }
        }
      }

      return new Response(
        JSON.stringify({
          isVerified,
          phoneNumber,
          tokenHash,
          email,
          message: isVerified ? "Phone verified successfully!" : (data.message || "Invalid or expired OTP code"),
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    } else {
      return new Response(JSON.stringify({ error: "Invalid action. Must be 'send' or 'verify'" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }
  } catch (error: any) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
