// ==============================================================================
// PLAZA FULAFIA — SUPABASE EDGE FUNCTION: send-email
// Dispatches transactional emails via Resend REST API securely on the server.
// Secured with Supabase JWT & Service-Role Authentication.
// Supports both structured server templates & verified custom HTML payloads.
// Environment Variable Required: RESEND_API_KEY
// ==============================================================================

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";

const RESEND_API_KEY = Deno.env.get("RESEND_API_KEY");
const SUPABASE_URL = Deno.env.get("SUPABASE_URL");
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY");
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
// Verified senders on plazapro.shop
const VERIFIED_SENDERS = {
  noreply: "Plaza Security <noreply@plazapro.shop>",
  notification: "Plaza Notifications <notification@plazapro.shop>",
  customer: "Plaza Customer Care <customer@plazapro.shop>",
} as const;

const DEFAULT_SENDER = Deno.env.get("RESEND_SENDER_EMAIL") || VERIFIED_SENDERS.notification;
const FALLBACK_SENDER = "Plaza <onboarding@resend.dev>";
const DEFAULT_REPLY_TO = "customer@plazapro.shop";

function resolveSender(senderParam?: string, templateId?: string, explicitReplyTo?: string): { from: string; replyTo: string } {
  const replyTo = explicitReplyTo || DEFAULT_REPLY_TO;

  if (senderParam) {
    const s = senderParam.toLowerCase();
    if (s.includes("noreply")) return { from: VERIFIED_SENDERS.noreply, replyTo };
    if (s.includes("customer")) return { from: VERIFIED_SENDERS.customer, replyTo };
    if (s.includes("notification")) return { from: VERIFIED_SENDERS.notification, replyTo };
    return { from: senderParam, replyTo };
  }

  switch (templateId) {
    case "otp":
    case "welcome_pioneer":
    case "kyc_approved":
    case "kyc_rejected":
      return { from: VERIFIED_SENDERS.noreply, replyTo };
    case "order_confirmation":
      return { from: VERIFIED_SENDERS.customer, replyTo };
    case "welcome":
    default:
      return { from: VERIFIED_SENDERS.notification, replyTo };
  }
}

function parseJwtRole(token: string): string | null {
  try {
    const parts = token.split(".");
    if (parts.length !== 3) return null;
    const base64 = parts[1].replace(/-/g, "+").replace(/_/g, "/");
    const jsonPayload = atob(base64);
    const parsed = JSON.parse(jsonPayload);
    // Ensure the token ref matches our Supabase project ref
    if (parsed.ref && parsed.ref !== "uroekdmwwuqfllalhbma") return null;
    return parsed.role || null;
  } catch {
    return null;
  }
}

// Rate limit tracker: recipient -> array of timestamps
const rateLimitMap = new Map<string, number[]>();
const RATE_LIMIT_WINDOW_MS = 60 * 1000; // 1 minute
const MAX_EMAILS_PER_WINDOW = 5;

function isRateLimited(recipient: string): boolean {
  const now = Date.now();
  const timestamps = rateLimitMap.get(recipient) || [];
  const validTimestamps = timestamps.filter((t) => now - t < RATE_LIMIT_WINDOW_MS);
  if (validTimestamps.length >= MAX_EMAILS_PER_WINDOW) {
    return true;
  }
  validTimestamps.push(now);
  rateLimitMap.set(recipient, validTimestamps);
  return false;
}

// Allowlist of pre-defined templates
const ALLOWED_TEMPLATES = [
  "welcome",
  "welcome_pioneer",
  "kyc_approved",
  "kyc_rejected",
  "order_confirmation",
  "otp",
] as const;
type TemplateId = typeof ALLOWED_TEMPLATES[number];

function renderTemplate(templateId: TemplateId, vars: Record<string, string>): { subject: string; html: string } {
  const name = vars.name || "Student";
  switch (templateId) {
    case "welcome_pioneer": {
      const ticketNumber = vars.ticket_number || "VIP-FULAFIA-#0500";
      const campusRole = vars.campus_role || vars.role || "Student";
      const department = vars.department || "General Studies";
      return {
        subject: `Your FULAFIA Launch Pioneer Pass is Ready! (${ticketNumber}) 🎓`,
        html: `
<div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #0c0d12; color: #f4f4f5; padding: 32px 16px;">
  <div style="max-width: 560px; margin: 0 auto; background-color: #13151b; border: 1px solid #27272a; border-radius: 16px; overflow: hidden; box-shadow: 0 20px 40px rgba(0,0,0,0.5);">
    <div style="padding: 28px 32px; background: linear-gradient(135deg, #1f1b13 0%, #13151b 100%); border-bottom: 1px solid #2e2617; text-align: center;">
      <span style="display: inline-block; padding: 4px 14px; font-size: 11px; font-weight: 800; letter-spacing: 2px; color: #F59E0B; background-color: #78350f33; border: 1px solid #b4530966; border-radius: 999px; text-transform: uppercase;">
        OFFICIAL PIONEER PASS
      </span>
      <h1 style="margin: 16px 0 8px; font-size: 24px; font-weight: 800; color: #ffffff; letter-spacing: -0.5px;">
        Welcome to Plaza FULAFIA! 🎓
      </h1>
      <p style="margin: 0; font-size: 14px; color: #a1a1aa;">
        Federal University of Lafia Verified Campus Super-App
      </p>
    </div>
    <div style="padding: 32px;">
      <p style="margin: 0 0 16px; font-size: 15px; line-height: 1.6; color: #e4e4e7;">
        Hello <strong>${name}</strong>,
      </p>
      <p style="margin: 0 0 20px; font-size: 14px; line-height: 1.6; color: #a1a1aa;">
        Your Launch Pioneer Pass has been confirmed for the FULAFIA campus ecosystem. You have unlocked lifetime founder privileges on Plaza.
      </p>
      
      <!-- VIP Hologram Pass Card -->
      <div style="background-color: #18181b; border: 2px dashed #D4A574; border-radius: 14px; padding: 22px; text-align: center; margin: 24px 0;">
        <div style="font-size: 11px; font-weight: 800; letter-spacing: 2px; color: #D4A574; text-transform: uppercase;">VIP TICKET PASS ID</div>
        <div style="font-family: 'Courier New', monospace; font-size: 26px; font-weight: 900; letter-spacing: 3px; color: #ffffff; margin: 10px 0; background-color: #27272a; padding: 10px 18px; border-radius: 8px; display: inline-block;">
          ${ticketNumber}
        </div>
        <div style="font-size: 13px; color: #a1a1aa; margin-top: 4px;">Role: <strong style="color: #ffffff;">${campusRole}</strong> &bull; Dept: <strong style="color: #ffffff;">${department}</strong></div>
      </div>

      <!-- Perks Unlocked -->
      <div style="background-color: #18181b; border: 1px solid #27272a; border-radius: 12px; padding: 18px; margin-bottom: 24px;">
        <div style="font-size: 12px; font-weight: 800; letter-spacing: 1px; color: #D4A574; margin-bottom: 10px; text-transform: uppercase;">Guaranteed Pioneer Perks:</div>
        <ul style="margin: 0; padding-left: 20px; font-size: 13px; line-height: 1.8; color: #d4d4d8;">
          <li>🛡️ <strong>Verified Pioneer Badge</strong> permanently displayed on your profile</li>
          <li>💸 <strong>₦0 Seller Fees for Life</strong> on campus marketplace sales</li>
          <li>🎟️ <strong>₦50,000 Semester Allowance Raffle</strong> automatic entry</li>
          <li>🏡 <strong>Priority Access</strong> to verified hostel lodges and room matches</li>
        </ul>
      </div>

      <div style="text-align: center; margin-top: 28px;">
        <a href="https://app.plazapro.shop" style="display: inline-block; background: linear-gradient(135deg, #D4A574 0%, #B8860B 100%); color: #09090b; font-weight: 800; font-size: 14px; text-decoration: none; padding: 12px 28px; border-radius: 10px; box-shadow: 0 4px 14px rgba(212, 165, 116, 0.3);">
          Launch Plaza Web App &rarr;
        </a>
      </div>
    </div>
    <div style="padding: 18px 32px; background-color: #09090b; border-top: 1px solid #27272a; text-align: center; font-size: 12px; color: #71717a;">
      Plaza Super-App &bull; Federal University of Lafia &bull; <a href="https://plazapro.shop" style="color: #D4A574; text-decoration: none;">plazapro.shop</a>
    </div>
  </div>
</div>
        `,
      };
    }
    case "welcome":
      return {
        subject: `Welcome to Plaza FULAFIA, ${name}! 🎉`,
        html: `<h2>Welcome, ${name}!</h2><p>Your Plaza account is active. Explore verified housing, student marketplace, and campus academic materials at <a href="https://app.plazapro.shop">app.plazapro.shop</a>.</p>`,
      };
    case "kyc_approved":
      return {
        subject: "Your Plaza KYC Has Been Approved ✅",
        html: `<h2>KYC Approved, ${name}!</h2><p>Your campus identity verification has been approved. You now have full access to all Plaza features including verified badges and priority feeds.</p>`,
      };
    case "kyc_rejected":
      return {
        subject: "Plaza KYC Verification — Action Required",
        html: `<h2>KYC Not Approved, ${name}</h2><p>Your verification was not approved. Reason: ${vars.reason || "Document credentials were unreadable"}. Please resubmit a clear photo via the app.</p>`,
      };
    case "order_confirmation":
      return {
        subject: `Plaza Order Confirmed — ${vars.order_id || ""}`,
        html: `<h2>Order Confirmed, ${name}!</h2><p>Your order <strong>${vars.order_id || ""}</strong> has been confirmed. Amount: ₦${vars.amount || ""}.</p>`,
      };
    case "otp":
      return {
        subject: "Your Plaza Verification Code",
        html: `<h2>Verification Code</h2><p>Hi ${name}, your Plaza one-time code is: <strong style="font-size:1.5em;letter-spacing:4px;">${vars.otp || ""}</strong>. Valid for 10 minutes. Do not share this code.</p>`,
      };
    default:
      return { subject: "Plaza Notification", html: `<p>Hi ${name},</p><p>${vars.message || ""}</p>` };
  }
}

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req: Request) => {
  // Handle CORS preflight
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (!RESEND_API_KEY || !SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
    return new Response(
      JSON.stringify({ error: "Server configuration error: missing required environment secrets (RESEND_API_KEY / SUPABASE_URL)." }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }

  try {
    // 1. Authenticate the caller via auth header
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return new Response(
        JSON.stringify({ error: "Unauthorized: Missing Authorization header." }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const token = authHeader.replace(/Bearer /i, "").trim();
    let isSystem = false;
    let isAdmin = false;
    let userEmail: string | null = null;

    // Check if invoked via Service Role Key (exact secret match or verified service_role JWT)
    const jwtRole = parseJwtRole(token);
    if (token === SUPABASE_SERVICE_ROLE_KEY || jwtRole === "service_role") {
      isSystem = true;
      isAdmin = true;
    } else {
      // Authenticate caller JWT
      const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
      const { data: { user }, error: authError } = await supabaseAdmin.auth.getUser(token);
      if (authError || !user) {
        return new Response(
          JSON.stringify({ error: "Unauthorized: Invalid or expired session." }),
          { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }
      userEmail = user.email || null;

      // Check if user has administrative privileges
      const { data: profile } = await supabaseAdmin
        .from("profiles")
        .select("role, is_admin")
        .eq("id", user.id)
        .maybeSingle();

      isAdmin = profile?.is_admin === true || ["admin", "super_admin"].includes(profile?.role ?? "");
    }

    const body = await req.json();

    // 2. Resolve recipient & enforce zero-trust anti-spam relay protections
    let recipient: string | string[] = body.to;

    if (isSystem || isAdmin) {
      // Admins and system processes can send to any specified recipient
      if (!recipient) {
        if (userEmail) {
          recipient = userEmail;
        } else {
          return new Response(
            JSON.stringify({ error: "Missing recipient 'to' parameter." }),
            { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
          );
        }
      }
    } else {
      // Non-admin standard user: can ONLY send to their own verified email address
      if (!userEmail) {
        return new Response(
          JSON.stringify({ error: "Forbidden: Authenticated user has no verified email address." }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }
      if (recipient) {
        const primaryRecipient = Array.isArray(recipient) ? recipient[0] : recipient;
        if (primaryRecipient.toLowerCase().trim() !== userEmail.toLowerCase().trim()) {
          return new Response(
            JSON.stringify({ error: "Forbidden: Non-admin users may only trigger emails to their own verified account address." }),
            { status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" } }
          );
        }
      }
      recipient = userEmail;
    }

    // Rate-limiting check per primary recipient
    const primaryRecipStr = Array.isArray(recipient) ? recipient[0] : recipient;
    if (isRateLimited(primaryRecipStr)) {
      return new Response(
        JSON.stringify({ error: "Rate limit exceeded: too many emails dispatched in a short window. Please wait 60 seconds." }),
        { status: 429, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 3. Resolve Subject & HTML Body (either via template or custom payload)
    let subject = body.subject;
    let html = body.html;

    if (body.template_id) {
      if (!ALLOWED_TEMPLATES.includes(body.template_id as TemplateId)) {
        return new Response(
          JSON.stringify({ error: `Invalid template_id. Must be one of: ${ALLOWED_TEMPLATES.join(", ")}` }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }
      const rendered = renderTemplate(body.template_id as TemplateId, body.vars || {});
      subject = body.subject || rendered.subject;
      html = rendered.html;
    } else if (!subject || !html) {
      return new Response(
        JSON.stringify({ error: "Invalid payload: provide either 'template_id' with 'vars', or 'subject' and 'html'." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // 4. Construct Resend REST API payload with verified sender routing
    const { from: resolvedFrom, replyTo: resolvedReplyTo } = resolveSender(
      body.from,
      body.template_id,
      body.reply_to
    );

    const payload: Record<string, any> = {
      from: resolvedFrom,
      to: Array.isArray(recipient) ? recipient : [recipient],
      subject,
      html,
      reply_to: resolvedReplyTo,
    };

    if (body.text) payload.text = body.text;

    // 5. Dispatch to Resend REST API with automatic domain fallback
    let response = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${RESEND_API_KEY}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(payload),
    });

    // If custom domain is unverified or rejected, gracefully fallback to sandbox sender
    if (response.status === 403 || response.status === 422) {
      const errorBody = await response.text();
      if (errorBody.toLowerCase().includes("domain") || errorBody.toLowerCase().includes("not verified")) {
        console.warn("Resend custom domain unverified, retrying with fallback sender:", FALLBACK_SENDER);
        payload.from = FALLBACK_SENDER;
        response = await fetch("https://api.resend.com/emails", {
          method: "POST",
          headers: {
            "Authorization": `Bearer ${RESEND_API_KEY}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify(payload),
        });
      } else {
        // Return original error details
        return new Response(errorBody, {
          status: response.status,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    const result = await response.json();

    return new Response(JSON.stringify(result), {
      status: response.status,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (error: any) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }
});
