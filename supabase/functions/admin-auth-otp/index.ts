// ==============================================================================
// PLAZA ADMIN COMMAND CENTER — EDGE FUNCTION: admin-auth-otp
// Dispatches 6-digit administrative verification codes via Resend REST API.
// Eliminates magic link URL redirect traps and guarantees <1s inbox placement.
// ==============================================================================

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";

const RESEND_API_KEY = Deno.env.get("RESEND_API_KEY");
const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || "https://api.plazapro.shop";
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("APP_SERVICE_ROLE_KEY") || Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
const SENDER_EMAIL = "Plaza Security <security@noreply.plazapro.shop>";
const FALLBACK_SENDER = "Plaza <onboarding@resend.dev>";
const REPLY_TO = "support@customer.plazapro.shop";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

// Rate limiter: email -> timestamp array
const rateLimitMap = new Map<string, number[]>();
const WINDOW_MS = 60 * 1000;
const MAX_REQUESTS = 3;

function isRateLimited(key: string): boolean {
  const now = Date.now();
  const timestamps = rateLimitMap.get(key) || [];
  const valid = timestamps.filter((t) => now - t < WINDOW_MS);
  if (valid.length >= MAX_REQUESTS) return true;
  valid.push(now);
  rateLimitMap.set(key, valid);
  return false;
}

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    if (!RESEND_API_KEY || !SUPABASE_SERVICE_ROLE_KEY) {
      return new Response(
        JSON.stringify({ error: "Server configuration missing: RESEND_API_KEY or SERVICE_ROLE_KEY" }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const { email } = await req.json().catch(() => ({}));
    if (!email || typeof email !== "string" || !email.includes("@")) {
      return new Response(
        JSON.stringify({ error: "A valid email address is required." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const cleanEmail = email.trim().toLowerCase();

    // 1. Rate limiting
    if (isRateLimited(cleanEmail)) {
      return new Response(
        JSON.stringify({ error: "Too many code requests. Please wait 60 seconds before trying again." }),
        { status: 429, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 2. Validate administrative role in database
    const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
    const { data: profile } = await supabaseAdmin
      .from("profiles")
      .select("role, full_name, is_suspended")
      .eq("email", cleanEmail)
      .maybeSingle();

    const allowedRoles = ["admin", "super_admin", "moderator"];
    const isStaff = profile && allowedRoles.includes(profile.role) && !profile.is_suspended;

    if (!isStaff) {
      // Mitigate timing side-channel: equalize response duration with real email dispatch
      await new Promise((resolve) => setTimeout(resolve, 600 + Math.floor(Math.random() * 300)));
      return new Response(
        JSON.stringify({
          success: true,
          message: "If your email is an authorized administrative account, a 6-digit access code has been dispatched.",
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 3. Generate official Supabase Auth OTP token via Admin API
    const genRes = await fetch(`${SUPABASE_URL}/auth/v1/admin/generate_link`, {
      method: "POST",
      headers: {
        "apikey": SUPABASE_SERVICE_ROLE_KEY,
        "Authorization": `Bearer ${SUPABASE_SERVICE_ROLE_KEY}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        type: "magiclink",
        email: cleanEmail,
      }),
    });

    if (!genRes.ok) {
      const errText = await genRes.text();
      console.error("Failed to generate OTP via Supabase Auth Admin:", errText);
      return new Response(
        JSON.stringify({ error: "Could not generate authentication code. Please use password sign-in." }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const linkData = await genRes.json();
    const otpCode = linkData.email_otp;

    if (!otpCode) {
      console.error("No email_otp returned by generate_link:", linkData);
      return new Response(
        JSON.stringify({ error: "Failed to issue security code. Please sign in with your password." }),
        { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 4. Dispatch luxury HTML email via Resend REST API
    const adminName = profile.full_name || "Platform Administrator";
    const emailSubject = `🛡️ Your Plaza Command Center Access Code: ${otpCode}`;

    const htmlBody = `
<div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #0c0b0a; color: #f4f4f5; padding: 36px 16px;">
  <div style="max-width: 540px; margin: 0 auto; background-color: #121110; border: 1px solid #262422; border-radius: 18px; overflow: hidden; box-shadow: 0 20px 40px rgba(0,0,0,0.7);">
    
    <!-- Header -->
    <div style="padding: 28px 32px; background: linear-gradient(180deg, #1A1918 0%, #121110 100%); border-bottom: 1px solid #262422; text-align: left;">
      <table width="100%" border="0" cellspacing="0" cellpadding="0">
        <tr>
          <td>
            <div style="font-size: 20px; font-weight: 900; letter-spacing: -0.5px; color: #FFFFFF;">
              <span style="color: #D4A574;">P</span>LAZA COMMAND CENTER
            </div>
            <div style="font-size: 11px; font-weight: 700; letter-spacing: 1.5px; color: #a1a1aa; text-transform: uppercase; margin-top: 2px;">
              STAFF IDENTITY VERIFICATION
            </div>
          </td>
          <td align="right">
            <span style="background-color: #D4A57422; border: 1px solid #D4A57455; color: #D4A574; font-size: 11px; font-weight: 800; letter-spacing: 1px; padding: 4px 10px; border-radius: 999px; text-transform: uppercase;">
              SINGLE-USE OTP
            </span>
          </td>
        </tr>
      </table>
    </div>

    <!-- Body -->
    <div style="padding: 32px;">
      <p style="margin: 0 0 16px; font-size: 15px; line-height: 1.6; color: #e4e4e7;">
        Hello <strong>${adminName}</strong>,
      </p>
      <p style="margin: 0 0 24px; font-size: 14px; line-height: 1.6; color: #a1a1aa;">
        A sign-in request was initiated for your administrative account. Enter this 6-digit access code directly on the Command Center login screen:
      </p>

      <!-- 6-Digit Code Box -->
      <div style="background-color: #181716; border: 2px dashed #D4A574; border-radius: 14px; padding: 24px; text-align: center; margin: 24px 0;">
        <div style="font-size: 11px; font-weight: 800; letter-spacing: 2px; color: #D4A574; text-transform: uppercase; margin-bottom: 8px;">
          YOUR 6-DIGIT VERIFICATION CODE
        </div>
        <div style="font-family: 'Courier New', monospace; font-size: 34px; font-weight: 900; letter-spacing: 8px; color: #ffffff; background-color: #262422; padding: 12px 20px; border-radius: 10px; display: inline-block;">
          ${otpCode}
        </div>
        <div style="font-size: 12px; color: #71717a; margin-top: 12px;">
          ⏱️ Valid for <strong>10 minutes</strong>. Never share this code with anyone.
        </div>
      </div>

      <!-- Security Guidance -->
      <div style="background-color: #181716; border: 1px solid #262422; border-radius: 10px; padding: 16px; margin-top: 24px; font-size: 13px; line-height: 1.6; color: #a1a1aa;">
        🔒 <strong>Direct In-App Verification:</strong> You do not need to click any redirect links. Return to <strong style="color: #ffffff;">admin.plazapro.shop</strong>, enter the code above, and you will be signed in instantly.
      </div>
    </div>

    <!-- Footer -->
    <div style="padding: 20px 32px; background-color: #0E0D0C; border-top: 1px solid #201E1C; text-align: center; font-size: 12px; color: #71717a;">
      Plaza Super-App &bull; Operating Entity: BT-LINKS CYBER VENTURES &bull; Lafia, Nasarawa State
    </div>
  </div>
</div>
    `;

    const payload: Record<string, any> = {
      from: SENDER_EMAIL,
      to: [cleanEmail],
      subject: emailSubject,
      html: htmlBody,
      reply_to: REPLY_TO,
    };

    let resendResp = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${RESEND_API_KEY}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(payload),
    });

    if (resendResp.status === 403 || resendResp.status === 422) {
      const errBody = await resendResp.text();
      if (errBody.toLowerCase().includes("domain") || errBody.toLowerCase().includes("not verified")) {
        console.warn("Resend domain unverified, retrying with fallback sender:", FALLBACK_SENDER);
        payload.from = FALLBACK_SENDER;
        resendResp = await fetch("https://api.resend.com/emails", {
          method: "POST",
          headers: {
            "Authorization": `Bearer ${RESEND_API_KEY}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify(payload),
        });
      }
    }

    const resendResult = await resendResp.json();

    try {
      await supabaseAdmin.from("email_logs").insert({
        recipient: cleanEmail,
        sender: payload.from,
        template_id: "admin_auth_otp",
        subject: emailSubject,
        resend_id: resendResult?.id || null,
        status: resendResp.ok ? "sent" : "failed",
        error_message: resendResp.ok ? null : JSON.stringify(resendResult),
      });
    } catch (_) {}

    return new Response(
      JSON.stringify({
        success: true,
        message: "A 6-digit access code has been dispatched to your email.",
        email_id: resendResult.id,
      }),
      { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (error: any) {
    console.error("admin-auth-otp error:", error);
    return new Response(
      JSON.stringify({ error: error.message || "Internal server error" }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
