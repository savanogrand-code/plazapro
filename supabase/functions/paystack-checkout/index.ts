// ==============================================================================
// PLAZA PRO — SUPABASE EDGE FUNCTION: paystack-checkout
// Handles Paystack transactions for Paid Event Tickets, Listing Bumps, and Webhooks.
// Secured with Supabase JWT Authentication and zero-trust server-side secrets.
// Supports Paystack Webhook (x-paystack-signature HMAC SHA-512 verification).
// ==============================================================================

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient, type SupabaseClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";

const PAYSTACK_SECRET_KEY = Deno.env.get("PAYSTACK_SECRET_KEY");
const SUPABASE_URL = Deno.env.get("SUPABASE_URL");
const SUPABASE_ANON_KEY = Deno.env.get("APP_ANON_KEY") || Deno.env.get("SUPABASE_ANON_KEY");
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("APP_SERVICE_ROLE_KEY") || Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-paystack-signature",
};

async function verifyPaystackSignature(rawBody: string, signature: string, secretKey: string): Promise<boolean> {
  try {
    const encoder = new TextEncoder();
    const key = await crypto.subtle.importKey(
      "raw",
      encoder.encode(secretKey),
      { name: "HMAC", hash: "SHA-512" },
      false,
      ["sign"]
    );
    const sig = await crypto.subtle.sign("HMAC", key, encoder.encode(rawBody));
    const hashArray = Array.from(new Uint8Array(sig));
    const hashHex = hashArray.map((b) => b.toString(16).padStart(2, "0")).join("");
    return hashHex.toLowerCase() === signature.toLowerCase();
  } catch (e) {
    console.error("Signature verification error:", e);
    return false;
  }
}

async function fulfillPayment(
  supabaseAdmin: SupabaseClient,
  reference: string,
  amountKobo: number,
  channel: string,
  metadata: Record<string, any>,
  paidAt?: string
) {
  const mappedTxStatus = "success";
  const userId = metadata?.user_id;
  const purpose = metadata?.purpose;

  // 1. Update public.transactions table (Admin Ledger)
  try {
    await supabaseAdmin
      .from("transactions")
      .update({
        status: mappedTxStatus,
        channel: channel || "card",
      })
      .eq("reference", reference);
  } catch (txErr) {
    console.error("Transactions status update error:", txErr);
  }

  // 2. Also update payments table if exists
  try {
    await supabaseAdmin
      .from("payments")
      .update({
        status: mappedTxStatus,
        channel: channel,
        paid_at: paidAt ? new Date(paidAt).toISOString() : new Date().toISOString(),
      })
      .eq("reference", reference);
  } catch (_) {}

  // 3. FULFILLMENT: EVENT TICKET
  let createdTicket = null;
  if (purpose === "event_ticket" && metadata?.event_id) {
    const { data: existingTicket } = await supabaseAdmin
      .from("event_tickets")
      .select()
      .eq("payment_reference", reference)
      .maybeSingle();

    if (existingTicket) {
      createdTicket = existingTicket;
    } else {
      const { data: eventData } = await supabaseAdmin
        .from("campus_events")
        .select()
        .eq("id", metadata.event_id)
        .single();

      if (eventData) {
        const randCode = `PLZ-EVT-${crypto.randomUUID().slice(0, 8).toUpperCase()}`;
        const ticketInsert = {
          event_id: eventData.id,
          event_title: eventData.title,
          venue: eventData.venue,
          event_date: eventData.event_date,
          time_string: eventData.time_string,
          banner_url: eventData.banner_url,
          user_id: userId,
          user_name: metadata.user_name || "Guest",
          ticket_type: metadata.ticket_type || "regular",
          price_paid: Math.round(amountKobo / 100),
          ticket_code: randCode,
          payment_reference: reference,
          is_paid: true,
          payment_method: channel || "paystack",
          status: "valid",
          purchased_at: new Date().toISOString(),
        };

        const { data: newTicket, error: ticketErr } = await supabaseAdmin
          .from("event_tickets")
          .insert(ticketInsert)
          .select()
          .single();

        if (!ticketErr && newTicket) {
          createdTicket = newTicket;
          await supabaseAdmin
            .from("campus_events")
            .update({
              attendees_count: (eventData.attendees_count || 0) + 1,
            })
            .eq("id", eventData.id);
        }
      }
    }
  }

  // 4. FULFILLMENT: LISTING BUMP / BOOST
  let updatedListing = null;
  if ((purpose === "listing_bump" || purpose === "listing_boost") && metadata?.listing_id) {
    const bumpDays = parseInt(metadata.bump_days || "7", 10);
    const featuredUntil = new Date(Date.now() + bumpDays * 24 * 60 * 60 * 1000).toISOString();
    const bumpedAt = new Date().toISOString();

    if (metadata.listing_type === "marketplace") {
      const { data: mkt } = await supabaseAdmin
        .from("marketplace_listings")
        .update({
          is_featured: true,
          is_boosted: true,
          boost_expires_at: featuredUntil,
          featured_until: featuredUntil,
          bumped_at: bumpedAt,
        })
        .eq("id", metadata.listing_id)
        .select()
        .single();
      updatedListing = mkt;
    } else {
      const { data: hsg } = await supabaseAdmin
        .from("listings")
        .update({
          is_featured: true,
          is_boosted: true,
          boost_expires_at: featuredUntil,
          featured_until: featuredUntil,
          bumped_at: bumpedAt,
        })
        .eq("id", metadata.listing_id)
        .select()
        .single();
      updatedListing = hsg;
    }
  }

  // 5. FULFILLMENT: POSTING FEE (an event or service). The database knows what the reference is for and what it costs,
  // so nothing in the metadata is trusted, and a second call changes nothing.
  let postStatus: string | null = null;
  if (purpose === "posting_fee") {
    const { data, error } = await supabaseAdmin.rpc("confirm_posting_fee", { p_reference: reference, p_amount: amountKobo / 100 });
    if (error) throw new Error(`Posting fee ${reference} is paid but not recorded: ${error.message}`); // Paystack sends the webhook again
    postStatus = data;
    if (data === "extra" || data === "short" || data === "unknown") console.error(`Posting fee ${reference}: ${data}, check for a refund`);
  }

  return { createdTicket, updatedListing, postStatus };
}

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (!PAYSTACK_SECRET_KEY || !SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY || !SUPABASE_ANON_KEY) {
    return new Response(
      JSON.stringify({ error: "Server configuration error: missing required environment secrets." }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }

  try {
    const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);
    const rawBody = await req.text();
    let body: any = {};
    try {
      body = JSON.parse(rawBody);
    } catch (_) {
      body = {};
    }

    const paystackSignature = req.headers.get("x-paystack-signature");

    // ########################################################################
    // 1. PAYSTACK WEBHOOK HANDLER (Asynchronous updates, Transfers, USSD)
    // ########################################################################
    if (paystackSignature) {
      const isValid = await verifyPaystackSignature(rawBody, paystackSignature, PAYSTACK_SECRET_KEY);
      if (!isValid) {
        console.warn("Invalid Paystack webhook signature rejected.");
        return new Response(JSON.stringify({ error: "Invalid signature" }), {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
      }

      const event = body.event;
      const data = body.data || {};
      console.log(`Received Paystack Webhook Event: ${event} for ref: ${data.reference}`);

      if (event === "charge.success") {
        const reference = data.reference;
        const amountKobo = data.amount;
        const channel = data.channel || "card";
        const metadata = data.metadata || {};
        const paidAt = data.paid_at;

        await fulfillPayment(supabaseAdmin, reference, amountKobo, channel, metadata, paidAt);
      }

      return new Response(JSON.stringify({ received: true }), {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    // ########################################################################
    // 2. CLIENT AUTHENTICATION (For In-App checkout initialization & verify)
    // ########################################################################
    const authHeader = req.headers.get("Authorization");
    const apiKeyHeader = req.headers.get("apikey");

    const token = authHeader ? authHeader.replace(/Bearer /i, "").trim() : "";
    const apiKey = apiKeyHeader ? apiKeyHeader.trim() : "";

    let isAuthorized = false;
    let authenticatedUserId: string | null = null;
    let authenticatedUserEmail: string | null = null;

    // A signed-in user's JWT always takes precedence. The public anon key is
    // sent with every app request, so it must never count as authorization
    // on its own (it used to, which left authenticatedUserId null and made
    // the payer come from client-supplied metadata.user_id).
    if (token && token !== SUPABASE_ANON_KEY && token !== SUPABASE_SERVICE_ROLE_KEY) {
      try {
        const { data: { user }, error: authError } = await supabaseAdmin.auth.getUser(token);
        if (!authError && user) {
          isAuthorized = true;
          authenticatedUserId = user.id;
          authenticatedUserEmail = user.email ?? null;
        }
      } catch (_) {}
    }
    const isServiceCall = !!SUPABASE_SERVICE_ROLE_KEY &&
      (token === SUPABASE_SERVICE_ROLE_KEY || apiKey === SUPABASE_SERVICE_ROLE_KEY);
    if (isServiceCall) isAuthorized = true;

    if (!isAuthorized) {
      return new Response(
        JSON.stringify({ error: "Unauthorized: Invalid API key or session." }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const { action } = body;

    // ########################################################################
    // ACTION: INITIALIZE TRANSACTION
    // ########################################################################
    if (action === "initialize") {
      const {
        amount: clientAmount,
        eventId,
        listingId,
        ticketTierId,
        quantity = 1,
        email,
        purpose,
        metadata,
        callback_url,
      } = body;

      let unitPriceKobo: number = 0;

      // 1. Event Ticket: Check event in database for authoritative pricing
      const targetEventId = eventId || metadata?.event_id;
      const targetTicketType = (ticketTierId || metadata?.ticket_type || "regular").toLowerCase();

      // Server-validated values written into Paystack metadata below.
      const serverMeta: Record<string, unknown> = {};
      // Resolve ids from either the top level or metadata. v1 sends them only
      // in metadata, and the old code then overwrote them with undefined, so
      // Paystack metadata had no event_id/listing_id and fulfillment skipped.
      const resolvedListingId = listingId || metadata?.listing_id;
      if (targetEventId) serverMeta.event_id = targetEventId;
      if (resolvedListingId) serverMeta.listing_id = resolvedListingId;

      if (purpose === "event_ticket" || (targetEventId && purpose !== "posting_fee")) {
        const { data: eventData } = await supabaseAdmin
          .from("campus_events")
          .select("regular_price, vip_price, is_free, status, event_date, capacity, attendees_count")
          .eq("id", targetEventId)
          .maybeSingle();

        const fail = (msg: string) => new Response(JSON.stringify({ error: msg }), {
          status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
        if (!eventData || eventData.status !== "active") return fail("This event is not available.");
        if (eventData.is_free) return fail("This is a free event. RSVP instead of paying.");
        if (new Date(eventData.event_date).getTime() < Date.now() - 12 * 3600 * 1000) return fail("This event has ended.");
        if ((eventData.capacity || 0) > 0 && (eventData.attendees_count || 0) >= eventData.capacity) return fail("This event is sold out.");

        const nairaPrice = targetTicketType === "vip" ? (eventData.vip_price || 0) : (eventData.regular_price || 0);
        if (nairaPrice <= 0) return fail("That ticket type is not on sale.");
        unitPriceKobo = Math.round(nairaPrice * 100);
        serverMeta.ticket_type = targetTicketType === "vip" ? "vip" : "regular";
      }

      // 2. Listing Boost / Bump: fixed server-side tiers (days -> NGN).
      // The client used to send the amount, so any price was accepted.
      const BOOST_TIERS: Record<number, number> = { 3: 500, 7: 1000, 14: 1800 };
      if (purpose === "listing_bump" || purpose === "listing_boost") {
        const days = parseInt(String(metadata?.bump_days ?? "7"), 10);
        const price = BOOST_TIERS[days];
        if (!price || !resolvedListingId) {
          return new Response(JSON.stringify({ error: "Invalid boost option." }), {
            status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
          });
        }
        unitPriceKobo = price * 100;
        serverMeta.bump_days = days;
      }

      const cleanPurpose = (purpose || "PAY").toUpperCase().replace(/[^A-Z0-9_]/g, "_");
      const reference = `PLZ_${cleanPurpose}_${Date.now()}_${crypto.randomUUID().slice(0, 8).toUpperCase()}`;

      // 3. Posting fee: the price an admin set for this section and campus. Only for the person's own, still unpaid post.
      if (purpose === "posting_fee") {
        const fail = (msg: string) => new Response(JSON.stringify({ error: msg }), {
          status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" },
        });
        if (!authenticatedUserId) return fail("Sign in to pay.");
        const { data: fee, error } = await supabaseAdmin.rpc("start_posting_fee", {
          p_user: authenticatedUserId, p_section: metadata?.section, p_post: metadata?.post_id, p_reference: reference,
        }).single();
        if (error || !fee) return fail(error?.code === "P0001" ? error.message : "We couldn't start this payment. Try again.");
        unitPriceKobo = fee.amount * 100;
        Object.assign(serverMeta, { section: metadata.section, post_id: metadata.post_id, title: fee.title, campus_id: fee.campus_id });
      }

      // 4. Fallback / General purpose: Use clientAmount
      const SERVER_PRICED = ["event_ticket", "listing_bump", "listing_boost", "posting_fee"];
      if (unitPriceKobo <= 0 && !SERVER_PRICED.includes(purpose) && !targetEventId && clientAmount && Number(clientAmount) > 0) {
        unitPriceKobo = Math.round(Number(clientAmount) * 100);
      }

      if (unitPriceKobo <= 0) {
        return new Response(
          JSON.stringify({ error: "Invalid payment amount or transaction parameters." }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      // Fulfillment issues exactly one ticket per payment reference (unique
      // constraint), so tickets are always bought one at a time.
      const effectiveQuantity = (purpose === "event_ticket" || purpose === "posting_fee" || targetEventId) ? 1 : Math.max(1, Math.min(10, Number(quantity) || 1));
      const amount = unitPriceKobo * effectiveQuantity;

      const userEmail = authenticatedUserEmail || email || "student@plaza.app";
      const userId = authenticatedUserId || (isServiceCall ? metadata?.user_id : null);
      if (!userId) {
        return new Response(
          JSON.stringify({ error: "Missing user identification." }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      let txType = "listing_boost";
      if (purpose === "event_ticket") txType = "event_ticket";
      else if (purpose === "food_order") txType = "food_order";
      else if (purpose === "posting_fee") txType = "posting_fee";
      else if (purpose === "escrow_hold") txType = "escrow_hold";

      // Insert pending record in public.transactions table (Admin Ledger)
      try {
        await supabaseAdmin.from("transactions").insert({
          id: reference,
          amount: Math.round(amount / 100), // store in naira
          currency: "NGN",
          status: "pending",
          type: txType,
          buyer_id: userId,
          buyer_name: metadata?.user_name || "Plaza member",
          reference: reference,
          channel: "card",
          metadata: {
            ...(metadata || {}),
            ...serverMeta,
            user_email: userEmail,
            purpose: purpose || "general",
            ticket_tier_id: ticketTierId,
            quantity: effectiveQuantity,
          },
          campus_id: serverMeta.campus_id || metadata?.campus_id || "fulafia",
        });
      } catch (txErr) {
        console.error("Transactions insert error:", txErr);
      }

      // Also insert in legacy payments table if exists
      try {
        await supabaseAdmin.from("payments").insert({
          user_id: userId,
          reference: reference,
          amount: Math.round(amount / 100), // store in naira
          purpose: purpose || "general",
          metadata: { ...(metadata || {}), ...serverMeta },
          status: "pending",
        });
      } catch (_) {}

      // Call Paystack Initialize REST API
      const paystackPayload = {
        email: userEmail,
        amount: Math.round(amount), // already in kobo
        reference: reference,
        callback_url: callback_url || "https://plazapro.shop/payment/callback",
        channels: ["card", "bank", "ussd", "qr", "bank_transfer"],
        metadata: {
          ...(metadata || {}),
          user_id: userId,
          purpose: purpose,
          ticket_tier_id: ticketTierId,
          quantity: effectiveQuantity,
          ...serverMeta,
          custom_fields: [
            {
              display_name: "Service",
              variable_name: "service",
              value: "Plaza Campus Super-App",
            },
          ],
        },
      };

      const paystackRes = await fetch("https://api.paystack.co/transaction/initialize", {
        method: "POST",
        headers: {
          Authorization: `Bearer ${PAYSTACK_SECRET_KEY}`,
          "Content-Type": "application/json",
        },
        body: JSON.stringify(paystackPayload),
      });

      const paystackData = await paystackRes.json();

      if (!paystackRes.ok || !paystackData.status) {
        return new Response(
          JSON.stringify({
            error: paystackData.message || "Failed to initialize transaction with Paystack.",
            details: paystackData,
          }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      return new Response(
        JSON.stringify({
          success: true,
          authorization_url: paystackData.data.authorization_url,
          access_code: paystackData.data.access_code,
          reference: reference,
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    // ########################################################################
    // ACTION: VERIFY TRANSACTION
    // ########################################################################
    if (action === "verify") {
      const { reference } = body;
      if (!reference) {
        return new Response(
          JSON.stringify({ error: "Missing transaction reference." }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      const verifyRes = await fetch(`https://api.paystack.co/transaction/verify/${encodeURIComponent(reference)}`, {
        method: "GET",
        headers: {
          Authorization: `Bearer ${PAYSTACK_SECRET_KEY}`,
        },
      });

      const verifyData = await verifyRes.json();

      if (!verifyRes.ok || !verifyData.status) {
        return new Response(
          JSON.stringify({
            error: verifyData.message || "Could not verify transaction with Paystack.",
            status: "failed",
          }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      const txStatus = verifyData.data.status; // 'success', 'abandoned', 'failed'
      const channel = verifyData.data.channel;
      const paidAt = verifyData.data.paid_at;
      const metadata = verifyData.data.metadata || {};

      if (txStatus !== "success") {
        // Record non-success status
        const mappedTxStatus = txStatus === "abandoned" ? "abandoned" : "failed";
        await supabaseAdmin
          .from("transactions")
          .update({ status: mappedTxStatus, channel: channel || "card" })
          .eq("reference", reference);

        return new Response(
          JSON.stringify({
            isSuccess: false,
            status: txStatus,
            message: `Transaction ${txStatus}.`,
          }),
          { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      // Fulfill successful payment
      const { createdTicket, updatedListing, postStatus } = await fulfillPayment(
        supabaseAdmin,
        reference,
        verifyData.data.amount,
        channel,
        metadata,
        paidAt
      );

      return new Response(
        JSON.stringify({
          isSuccess: true,
          status: "success",
          reference: reference,
          ticket: createdTicket,
          listing: updatedListing,
          postStatus,
        }),
        { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    return new Response(
      JSON.stringify({ error: `Unsupported action: ${action}` }),
      { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  } catch (err) {
    console.error("Paystack Checkout Edge Function Error:", err);
    return new Response(
      JSON.stringify({ error: err instanceof Error ? err.message : String(err) }),
      { status: 500, headers: { ...corsHeaders, "Content-Type": "application/json" } }
    );
  }
});
