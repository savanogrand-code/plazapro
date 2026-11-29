// ==============================================================================
// PLAZA FULAFIA — SUPABASE EDGE FUNCTION: send-email
// Dispatches transactional & batch emails via Resend REST API securely on the server.
// Secured with Supabase JWT & Service-Role Authentication.
// Supports structured server-side HTML-escaped templates + /emails/batch + email_logs.
// Environment Variable Required: RESEND_API_KEY
// ==============================================================================

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";

const RESEND_API_KEY = Deno.env.get("RESEND_API_KEY");
const SUPABASE_URL = Deno.env.get("SUPABASE_URL");
const SUPABASE_SERVICE_ROLE_KEY =
  Deno.env.get("APP_SERVICE_ROLE_KEY") || Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

// Verified Resend sender subdomains
const VERIFIED_SENDERS = {
  noreply: "Plaza Security <security@noreply.plazapro.shop>",
  notification: "Plaza Notifications <alerts@notifications.plazapro.shop>",
  customer: "Plaza Customer Care <support@customer.plazapro.shop>",
} as const;

const FALLBACK_SENDER = "Plaza <onboarding@resend.dev>";
const DEFAULT_REPLY_TO = "support@customer.plazapro.shop";

function escapeHtml(input: unknown): string {
  const str = String(input ?? "");
  return str
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function safeUrl(input: unknown, fallback = "https://plazapro.shop"): string {
  const str = String(input ?? "").trim();
  if (str.startsWith("https://") || str.startsWith("http://")) {
    return escapeHtml(str);
  }
  if (str.startsWith("/")) {
    return `https://plazapro.shop${escapeHtml(str)}`;
  }
  return fallback;
}

function resolveSender(
  senderParam?: string,
  templateId?: string,
  explicitReplyTo?: string
): { from: string; replyTo: string } {
  const replyTo = explicitReplyTo || DEFAULT_REPLY_TO;

  if (senderParam) {
    const s = senderParam.toLowerCase();
    if (s.includes("noreply") || s.includes("security")) {
      return { from: VERIFIED_SENDERS.noreply, replyTo };
    }
    if (s.includes("customer") || s.includes("support")) {
      return { from: VERIFIED_SENDERS.customer, replyTo };
    }
    if (s.includes("notification") || s.includes("alert")) {
      return { from: VERIFIED_SENDERS.notification, replyTo };
    }
  }

  switch (templateId) {
    case "otp":
    case "welcome":
    case "welcome_pioneer":
    case "kyc_approved":
    case "kyc_rejected":
      return { from: VERIFIED_SENDERS.noreply, replyTo };
    case "order_confirmation":
    case "event_ticket":
    case "deal_receipt":
      return { from: VERIFIED_SENDERS.customer, replyTo };
    case "broadcast_announcement":
    default:
      return { from: VERIFIED_SENDERS.notification, replyTo };
  }
}

// Rate limit tracker: recipient -> array of timestamps
const rateLimitMap = new Map<string, number[]>();
const RATE_LIMIT_WINDOW_MS = 60 * 1000;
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

const ALLOWED_TEMPLATES = [
  "welcome",
  "welcome_pioneer",
  "kyc_approved",
  "kyc_rejected",
  "event_ticket",
  "deal_receipt",
  "broadcast_announcement",
  "order_confirmation",
  "otp",
] as const;
type TemplateId = typeof ALLOWED_TEMPLATES[number];

function wrapVerdantEmail(opts: {
  badgeText: string;
  badgeColor?: string;
  title: string;
  bodyHtml: string;
  ctaUrl?: string;
  ctaLabel?: string;
  footerNote?: string;
}): string {
  const badgeColor = opts.badgeColor || "#D4A574";
  const ctaBlock = opts.ctaUrl && opts.ctaLabel
    ? `<div style="text-align: center; margin-top: 28px;">
        <a href="${safeUrl(opts.ctaUrl)}" style="display: inline-block; background: linear-gradient(135deg, #D4A574 0%, #B8860B 100%); color: #09090b; font-weight: 800; font-size: 14px; text-decoration: none; padding: 12px 28px; border-radius: 10px;">
          ${escapeHtml(opts.ctaLabel)} &rarr;
        </a>
      </div>`
    : "";

  return `
<div style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Helvetica, Arial, sans-serif; background-color: #0c0d12; color: #f4f4e5; padding: 32px 16px;">
  <div style="max-width: 560px; margin: 0 auto; background-color: #13151b; border: 1px solid #27272a; border-radius: 16px; overflow: hidden;">
    <div style="padding: 28px 32px; background: linear-gradient(135deg, #1f1b13 0%, #13151b 100%); border-bottom: 1px solid #2e2617; text-align: center;">
      <span style="display: inline-block; padding: 4px 14px; font-size: 11px; font-weight: 800; letter-spacing: 2px; color: ${escapeHtml(badgeColor)}; background-color: #27272a; border: 1px solid #3f3f46; border-radius: 999px; text-transform: uppercase;">
        ${escapeHtml(opts.badgeText)}
      </span>
      <h1 style="margin: 16px 0 8px; font-size: 22px; font-weight: 800; color: #ffffff;">
        ${opts.title}
      </h1>
    </div>
    <div style="padding: 28px 32px; font-size: 14px; line-height: 1.65; color: #d4d4d8;">
      ${opts.bodyHtml}
      ${ctaBlock}
    </div>
    <div style="padding: 16px 32px; background-color: #09090b; border-top: 1px solid #27272a; text-align: center; font-size: 12px; color: #71717a;">
      ${escapeHtml(opts.footerNote || "Plaza Super-App • Federal University of Lafia")} &bull;
      <a href="https://plazapro.shop" style="color: #D4A574; text-decoration: none;">plazapro.shop</a>
    </div>
  </div>
</div>`;
}

function renderTemplate(
  templateId: TemplateId,
  vars: Record<string, unknown>
): { subject: string; html: string } {
  const name = escapeHtml(vars.name || "Student");

  switch (templateId) {
    case "welcome_pioneer": {
      const ticketNumber = escapeHtml(vars.ticket_number || "VIP-FULAFIA-#0500");
      const campusRole = escapeHtml(vars.campus_role || vars.role || "Student");
      const department = escapeHtml(vars.department || "General Studies");
      return {
        subject: `Your FULAFIA Launch Pioneer Pass is Ready! (${ticketNumber})`,
        html: wrapVerdantEmail({
          badgeText: "OFFICIAL PIONEER PASS",
          title: "Welcome to Plaza FULAFIA!",
          bodyHtml: `
            <p>Hello <strong>${name}</strong>,</p>
            <p>Your Launch Pioneer Pass has been confirmed for the FULAFIA campus ecosystem.</p>
            <div style="background-color: #18181b; border: 2px dashed #D4A574; border-radius: 14px; padding: 20px; text-align: center; margin: 20px 0;">
              <div style="font-size: 11px; font-weight: 800; letter-spacing: 2px; color: #D4A574;">VIP TICKET PASS ID</div>
              <div style="font-family: 'Courier New', monospace; font-size: 24px; font-weight: 900; letter-spacing: 3px; color: #ffffff; margin: 10px 0; background-color: #27272a; padding: 10px 18px; border-radius: 8px; display: inline-block;">
                ${ticketNumber}
              </div>
              <div style="font-size: 13px; color: #a1a1aa;">Role: <strong style="color: #ffffff;">${campusRole}</strong> &bull; Dept: <strong style="color: #ffffff;">${department}</strong></div>
            </div>`,
          ctaUrl: "https://plazapro.shop",
          ctaLabel: "Launch Plaza Web App",
        }),
      };
    }

    case "welcome": {
      const role = String(vars.role || "student");
      const roleLabel = role === "landlord"
        ? "Verified Landlord"
        : role === "both"
        ? "Campus Host &amp; Student"
        : "FULAFIA Student";
      return {
        subject: `Welcome to Plaza FULAFIA, ${String(vars.name || "Student")}!`,
        html: wrapVerdantEmail({
          badgeText: "WELCOME TO PLAZA",
          title: `Welcome to the Verified Campus Ecosystem, ${name}!`,
          bodyHtml: `
            <p>Your account has been initialized as a <strong style="color: #D4A574;">${roleLabel}</strong>.</p>
            <p>Explore verified student hostels, peer-to-peer marketplace deals, roommate matching, and campus study materials at FULAFIA.</p>`,
          ctaUrl: "https://plazapro.shop/home",
          ctaLabel: "Explore Plaza Campus",
        }),
      };
    }

    case "kyc_approved":
      return {
        subject: "Your Plaza Campus Verification is Approved",
        html: wrapVerdantEmail({
          badgeText: "VERIFICATION APPROVED",
          badgeColor: "#10B981",
          title: `Congratulations, ${name}! You are now Verified`,
          bodyHtml: `
            <p>Our compliance team has verified your credentials for FULAFIA.</p>
            <ul style="padding-left: 20px; color: #d1fae5;">
              <li>Official Verified Badge on your profile and listings</li>
              <li>Priority listing placement in search and category feeds</li>
              <li>Full access to campus events and verified chats</li>
            </ul>`,
          ctaUrl: "https://plazapro.shop/profile",
          ctaLabel: "View Your Verified Profile",
        }),
      };

    case "kyc_rejected": {
      const reason = escapeHtml(vars.reason || "Submitted document was unclear or could not be verified.");
      return {
        subject: "Action Required: Plaza Verification Update",
        html: wrapVerdantEmail({
          badgeText: "VERIFICATION UPDATE",
          badgeColor: "#F59E0B",
          title: `Verification Needs Attention, ${name}`,
          bodyHtml: `
            <p>We could not approve your verification submission at this time.</p>
            <div style="background-color: #451a0355; border: 1px solid #f59e0b55; border-radius: 10px; padding: 14px; margin: 16px 0; color: #fde68a;">
              <strong>Reason:</strong> ${reason}
            </div>
            <p>Please resubmit a clear, well-lit photo of your Student ID or NIN in the app.</p>`,
          ctaUrl: "https://plazapro.shop/verification",
          ctaLabel: "Resubmit Verification",
        }),
      };
    }

    case "event_ticket": {
      const eventTitle = escapeHtml(vars.event_title || "Campus Event");
      const ticketCode = escapeHtml(vars.ticket_code || "");
      const ticketType = escapeHtml(String(vars.ticket_type || "regular").toUpperCase());
      const venue = escapeHtml(vars.venue || "FULAFIA Campus");
      const eventDate = escapeHtml(vars.event_date || "");
      const pricePaid = Number(vars.price_paid || 0);
      const priceText = pricePaid > 0 ? `₦${pricePaid.toLocaleString("en-NG")}` : "FREE RSVP";
      return {
        subject: `Your Event Ticket: ${String(vars.event_title || "Campus Event")} (${String(vars.ticket_code || "")})`,
        html: wrapVerdantEmail({
          badgeText: "EVENT ENTRY PASS",
          title: eventTitle,
          bodyHtml: `
            <p>Hi <strong>${name}</strong>, your entry pass is confirmed.</p>
            <div style="background-color: #18181b; border: 1px dashed #D4A574; border-radius: 12px; padding: 18px; text-align: center; margin: 18px 0;">
              <div style="font-size: 11px; color: #D4A574; font-weight: 700;">TICKET CODE (${ticketType})</div>
              <div style="font-family: 'Courier New', monospace; font-size: 22px; font-weight: 900; color: #ffffff; margin: 8px 0;">${ticketCode}</div>
              <div style="font-size: 13px; color: #a1a1aa;">${venue} &bull; ${eventDate} &bull; ${priceText}</div>
            </div>`,
          ctaUrl: "https://plazapro.shop/events",
          ctaLabel: "Open My Tickets",
        }),
      };
    }

    case "deal_receipt": {
      const itemTitle = escapeHtml(vars.item_title || "Campus Deal");
      const amount = Number(vars.amount || 0).toLocaleString("en-NG");
      const otherParty = escapeHtml(vars.other_party_name || "Verified Member");
      const isBuyer = String(vars.is_buyer) === "true";
      const dealId = escapeHtml(vars.deal_id || "");
      return {
        subject: `Plaza Deal Receipt — ${String(vars.item_title || "Campus Deal")}`,
        html: wrapVerdantEmail({
          badgeText: "DEAL COMPLETED",
          badgeColor: "#10B981",
          title: `Deal Receipt: ${itemTitle}`,
          bodyHtml: `
            <p>Hi <strong>${name}</strong>, your campus transaction has been marked as completed.</p>
            <div style="background-color: #18181b; border: 1px solid #27272a; border-radius: 12px; padding: 16px; margin: 16px 0;">
              <div><strong>Item:</strong> ${itemTitle}</div>
              <div><strong>Amount:</strong> ₦${amount}</div>
              <div><strong>${isBuyer ? "Seller" : "Buyer"}:</strong> ${otherParty}</div>
              <div><strong>Reference:</strong> ${dealId}</div>
            </div>`,
          ctaUrl: "https://plazapro.shop/chats",
          ctaLabel: "View Deal History",
        }),
      };
    }

    case "broadcast_announcement": {
      const title = escapeHtml(vars.title || "Plaza Campus Update");
      const message = escapeHtml(vars.message || "").replace(/\n/g, "<br/>");
      const category = escapeHtml(vars.category || "CAMPUS ANNOUNCEMENT");
      const actionUrl = vars.action_url ? String(vars.action_url) : "https://plazapro.shop";
      return {
        subject: String(vars.title || "Plaza Campus Update"),
        html: wrapVerdantEmail({
          badgeText: category,
          title,
          bodyHtml: `<p>Hello <strong>${name}</strong>,</p><p>${message}</p>`,
          ctaUrl: actionUrl,
          ctaLabel: "Open in Plaza",
        }),
      };
    }

    case "order_confirmation":
      return {
        subject: `Plaza Order Confirmed — ${String(vars.order_id || "")}`,
        html: wrapVerdantEmail({
          badgeText: "ORDER CONFIRMED",
          badgeColor: "#10B981",
          title: `Order Confirmed, ${name}!`,
          bodyHtml: `<p>Your order <strong>${escapeHtml(vars.order_id || "")}</strong> has been confirmed. Amount: ₦${escapeHtml(vars.amount || "")}.</p>`,
        }),
      };

    case "otp":
      return {
        subject: "Your Plaza Verification Code",
        html: wrapVerdantEmail({
          badgeText: "SECURITY CODE",
          title: "One-Time Verification Code",
          bodyHtml: `<p>Hi ${name}, your Plaza one-time code is:</p>
            <div style="font-family: 'Courier New', monospace; font-size: 28px; font-weight: 900; letter-spacing: 6px; color: #ffffff; background: #18181b; padding: 14px 20px; border-radius: 10px; text-align: center; margin: 16px 0;">${escapeHtml(vars.otp || "")}</div>
            <p>Valid for 10 minutes. Do not share this code with anyone.</p>`,
        }),
      };
  }
}

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

async function logEmail(
  supabaseAdmin: any,
  entry: {
    recipient: string;
    sender: string;
    template_id?: string | null;
    subject: string;
    resend_id?: string | null;
    status: string;
    error_message?: string | null;
    metadata?: Record<string, unknown>;
  }
) {
  try {
    await supabaseAdmin.from("email_logs").insert(entry);
  } catch (e) {
    console.warn("email_logs insert failed:", e);
  }
}

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (!RESEND_API_KEY || !SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
    return new Response(
      JSON.stringify({ error: "Server configuration error: missing required environment secrets (RESEND_API_KEY / SUPABASE_URL)." }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }

  const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

  try {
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

    if (SUPABASE_SERVICE_ROLE_KEY && token === SUPABASE_SERVICE_ROLE_KEY) {
      isSystem = true;
      isAdmin = true;
    } else {
      const { data: { user }, error: authError } = await supabaseAdmin.auth.getUser(token);
      if (authError || !user) {
        return new Response(
          JSON.stringify({ error: "Unauthorized: Invalid or expired session." }),
          { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }
      userEmail = user.email || null;

      const { data: profile } = await supabaseAdmin
        .from("profiles")
        .select("role, is_admin")
        .eq("id", user.id)
        .maybeSingle();

      isAdmin = profile?.is_admin === true || ["admin", "super_admin"].includes(profile?.role ?? "");
    }

    const body = await req.json();

    // ── BATCH MODE (Admin / System only, up to 100 items via /emails/batch) ──
    if (Array.isArray(body.batch)) {
      if (!isSystem && !isAdmin) {
        return new Response(
          JSON.stringify({ error: "Forbidden: Batch email dispatch requires admin privileges." }),
          { status: 403, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }
      const items = body.batch.slice(0, 100);
      const batchPayloads: Record<string, any>[] = [];
      const logMeta: { recipient: string; sender: string; template_id: string | null; subject: string }[] = [];

      for (const item of items) {
        const toAddr = String(item.to || "").trim();
        if (!toAddr || !toAddr.includes("@")) continue;

        let itemSubject = item.subject;
        let itemHtml = item.html;
        const tplId = item.template_id || body.template_id || null;

        if (tplId) {
          if (!ALLOWED_TEMPLATES.includes(tplId as TemplateId)) {
            return new Response(
              JSON.stringify({ error: `Invalid template_id: ${tplId}` }),
              { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
            );
          }
          const rendered = renderTemplate(tplId as TemplateId, item.vars || {});
          itemSubject = itemSubject || rendered.subject;
          itemHtml = rendered.html;
        }
        if (!itemSubject || !itemHtml) continue;

        const { from, replyTo } = resolveSender(item.from || body.from, tplId || undefined, item.reply_to || body.reply_to);
        batchPayloads.push({
          from,
          to: [toAddr],
          subject: itemSubject,
          html: itemHtml,
          reply_to: replyTo,
          ...(item.text ? { text: item.text } : {}),
        });
        logMeta.push({ recipient: toAddr, sender: from, template_id: tplId, subject: itemSubject });
      }

      if (batchPayloads.length === 0) {
        return new Response(
          JSON.stringify({ error: "No valid recipients in batch." }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      const batchRes = await fetch("https://api.resend.com/emails/batch", {
        method: "POST",
        headers: {
          "Authorization": `Bearer ${RESEND_API_KEY}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify(batchPayloads),
      });
      const batchResult = await batchRes.json();

      // Log batch results
      const ids: any[] = Array.isArray(batchResult?.data) ? batchResult.data : [];
      for (let i = 0; i < logMeta.length; i++) {
        await logEmail(supabaseAdmin, {
          ...logMeta[i],
          resend_id: ids[i]?.id || null,
          status: batchRes.ok ? "sent" : "failed",
          error_message: batchRes.ok ? null : JSON.stringify(batchResult),
          metadata: { batch: true },
        });
      }

      return new Response(JSON.stringify(batchResult), {
        status: batchRes.status,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // ── SINGLE EMAIL MODE ────────────────────────────────────────────────────
    let recipient: string | string[] = body.to;

    if (isSystem || isAdmin) {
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

    const primaryRecipStr = Array.isArray(recipient) ? recipient[0] : recipient;
    if (isRateLimited(primaryRecipStr)) {
      return new Response(
        JSON.stringify({ error: "Rate limit exceeded: too many emails dispatched in a short window. Please wait 60 seconds." }),
        { status: 429, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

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

    let response = await fetch("https://api.resend.com/emails", {
      method: "POST",
      headers: {
        "Authorization": `Bearer ${RESEND_API_KEY}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify(payload),
    });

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
        await logEmail(supabaseAdmin, {
          recipient: primaryRecipStr,
          sender: payload.from,
          template_id: body.template_id || null,
          subject,
          status: "failed",
          error_message: errorBody,
        });
        return new Response(errorBody, {
          status: response.status,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }
    }

    const result = await response.json();

    await logEmail(supabaseAdmin, {
      recipient: primaryRecipStr,
      sender: payload.from,
      template_id: body.template_id || null,
      subject,
      resend_id: result?.id || null,
      status: response.ok ? "sent" : "failed",
      error_message: response.ok ? null : JSON.stringify(result),
    });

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
