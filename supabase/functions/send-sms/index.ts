// ==============================================================================
// PLAZA FULAFIA — SUPABASE EDGE FUNCTION: send-sms
// Sends & verifies 6-digit Nigerian OTPs via Termii REST API on the server.
// Secured with Supabase JWT Authentication.
// Environment Variable Required: TERMII_API_KEY
// ==============================================================================

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";

const TERMII_API_KEY = Deno.env.get("TERMII_API_KEY") || "TLOPQWKyqjNVlolJhfctEczNgrQcLrCXeomzfKtYkzgrnnEmwpqsLqqnqjLtcI";
const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || "https://uroekdmwwuqfllalhbma.supabase.co";
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY") || "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InVyb2VrZG13d3VxZmxsYWxoYm1hIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODU4MTMwOTMsImV4cCI6MjEwMTM4OTA5M30.JdxGFWjr3JV4vV-tb6zuTpXiaoTz1xg1QAu5NH4PBSs";
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InVyb2VrZG13d3VxZmxsYWxoYm1hIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImlhdCI6MTc4NTgxMzA5MywiZXhwIjoyMTAxMzg5MDkzfQ.dTsuICIFWUy8qSZDYVwCeuMOhuzHU5BqSZLuGZ1ikDE";
const BASE_URL = "https://api.ng.termii.com/api";
const DEFAULT_SENDER = "N-Alert";   // Termii generic — carrier-whitelisted across all NG networks
const FALLBACK_SENDER = "OE Alert"; // Custom sender — may be silently dropped by carriers
const CHANNEL = "generic";          // 'dnd' not activated on this account — causes 400 Country Inactive

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req: Request) => {
  // Handle CORS preflight
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    // 1. Authenticate caller (valid Supabase JWT or Supabase anon key)
    const authHeader = req.headers.get("Authorization");
    const apiKeyHeader = req.headers.get("apikey");

const VALID_ANON_KEYS = new Set([
  Deno.env.get("SUPABASE_ANON_KEY") || "",
  "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InVyb2VrZG13d3VxZmxsYWxoYm1hIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODU4MTMwOTMsImV4cCI6MjEwMTM4OTA5M30.JdxGFWjr3JV4vV-tb6zuTpXiaoTz1xg1QAu5NH4PBSs",
  "sb_publishable_MjiUCxoPRe5rcLm2c5RELw_pxsLwBha",
  "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InVyb2VrZG13d3VxZmxsYWxoYm1hIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImlhdCI6MTc4NTgxMzA5MywiZXhwIjoyMTAxMzg5MDkzfQ.dTsuICIFWUy8qSZDYVwCeuMOhuzHU5BqSZLuGZ1ikDE",
]);

    const isAnonKeyValid =
      (apiKeyHeader && VALID_ANON_KEYS.has(apiKeyHeader)) ||
      (authHeader && VALID_ANON_KEYS.has(authHeader.replace(/Bearer /i, "").trim()));

    let isUserAuthenticated = false;
    let authenticatedUserId: string | null = null;
    if (authHeader && !isAnonKeyValid) {
      const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
        global: { headers: { Authorization: authHeader } },
      });

      const { data: { user }, error: authError } = await supabase.auth.getUser();
      if (!authError && user) {
        isUserAuthenticated = true;
        authenticatedUserId = user.id;
      }
    }

    if (!isAnonKeyValid && !isUserAuthenticated) {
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
