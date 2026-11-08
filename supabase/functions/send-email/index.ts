// ==============================================================================
// PLAZA FULAFIA — SUPABASE EDGE FUNCTION: send-email
// Dispatches transactional emails via Resend REST API securely on the server.
// Secured with Supabase JWT Authentication.
// F8: Restricted to template system; non-admins can only email themselves.
// Environment Variable Required: RESEND_API_KEY
// ==============================================================================

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";

const RESEND_API_KEY = Deno.env.get("RESEND_API_KEY");
const SUPABASE_URL = Deno.env.get("SUPABASE_URL");
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY");
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
const DEFAULT_SENDER = Deno.env.get("RESEND_SENDER_EMAIL") || "Plaza FULAFIA <notifications@plazapro.shop>";
const FALLBACK_SENDER = "Plaza <onboarding@resend.dev>";

// F8: Allowlist of valid template IDs — no arbitrary HTML accepted from non-admins
const ALLOWED_TEMPLATES = ["kyc_approved", "kyc_rejected", "order_confirmation", "otp", "welcome"] as const;
type TemplateId = typeof ALLOWED_TEMPLATES[number];

function renderTemplate(templateId: TemplateId, vars: Record<string, string>): { subject: string; html: string } {
  const name = vars.name || "Student";
  switch (templateId) {
    case "welcome":
      return {
        subject: "Welcome to Plaza FULAFIA! 🎉",
        html: `<h2>Welcome, ${name}!</h2><p>Your Plaza account is active. Explore verified housing, the marketplace, and more at <a href="https://app.plazapro.shop">app.plazapro.shop</a>.</p>`,
      };
    case "kyc_approved":
      return {
        subject: "Your Plaza KYC Has Been Approved ✅",
        html: `<h2>KYC Approved, ${name}!</h2><p>Your identity verification has been approved. You now have full access to all Plaza features.</p>`,
      };
    case "kyc_rejected":
      return {
        subject: "Plaza KYC Verification — Action Required",
        html: `<h2>KYC Not Approved, ${name}</h2><p>Your verification was not approved. Reason: ${vars.reason || "Documents unclear"}. Please resubmit via the app.</p>`,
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

  if (!RESEND_API_KEY || !SUPABASE_URL || !SUPABASE_ANON_KEY || !SUPABASE_SERVICE_ROLE_KEY) {
    return new Response(
      JSON.stringify({ error: "Server configuration error: missing required environment secrets." }),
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

    // Use service-role admin client to look up user & profile
    const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
    const { data: { user }, error: authError } = await supabaseAdmin.auth.getUser(
      authHeader.replace(/Bearer /i, "").trim()
    );
    if (authError || !user) {
      return new Response(
        JSON.stringify({ error: "Unauthorized: Invalid or expired session." }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // F8: Check if caller is admin
    const { data: profile } = await supabaseAdmin
      .from("profiles")
      .select("role")
      .eq("id", user.id)
      .single();
    const isAdmin = ["admin", "super_admin"].includes(profile?.role ?? "");

    const body = await req.json();

    // F8: Validate template_id — only allowed templates accepted
    if (!body.template_id || !ALLOWED_TEMPLATES.includes(body.template_id as TemplateId)) {
      return new Response(
        JSON.stringify({ error: "Invalid template_id. Must be one of: " + ALLOWED_TEMPLATES.join(", ") }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // F8: Non-admins can only send to themselves (derived from their auth token)
    const recipient = isAdmin && body.to ? body.to : user.email;
    if (!recipient) {
      return new Response(
        JSON.stringify({ error: "No recipient: user has no email address." }),
        { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // F8: Render template server-side — no raw HTML from client
    const { subject, html } = renderTemplate(body.template_id as TemplateId, body.vars || {});

    const payload: Record<string, any> = {
      from: DEFAULT_SENDER,
      to: Array.isArray(recipient) ? recipient : [recipient],
      subject,
      html,
    };

    if (body.reply_to) payload.reply_to = body.reply_to;

    // Dispatch to Resend REST API
    let response = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${RESEND_API_KEY}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(payload),
    });

    // If custom domain unverified, automatically fallback to sandbox sender
    if (response.status === 403 || response.status === 422) {
      const errorBody = await response.text();
      if (errorBody.toLowerCase().includes("domain")) {
        payload.from = FALLBACK_SENDER;
        response = await fetch("https://api.resend.com/emails", {
          method: "POST",
          headers: {
            "Authorization": `Bearer ${RESEND_API_KEY}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify(payload),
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
