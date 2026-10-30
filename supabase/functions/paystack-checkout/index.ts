// ==============================================================================
// PLAZA PRO — SUPABASE EDGE FUNCTION: paystack-checkout
// Handles Paystack transactions for Paid Event Tickets and Listing Bumps.
// Secured with Supabase JWT Authentication and zero-trust server-side secrets.
// Environment Variable Required: PAYSTACK_SECRET_KEY, SUPABASE_SERVICE_ROLE_KEY
// ==============================================================================

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.39.8";

const PAYSTACK_SECRET_KEY = Deno.env.get("PAYSTACK_SECRET_KEY") || "";
const SUPABASE_URL = Deno.env.get("SUPABASE_URL") || "";
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY") || "";
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
};

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const supabaseAdmin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

    // 1. Authenticate caller (valid Supabase JWT or Supabase anon key)
    const authHeader = req.headers.get("Authorization");
    const apiKeyHeader = req.headers.get("apikey");

    const isAnonKeyValid =
      (apiKeyHeader && apiKeyHeader === SUPABASE_ANON_KEY) ||
      (authHeader && authHeader.replace("Bearer ", "").trim() === SUPABASE_ANON_KEY);

    let isUserAuthenticated = false;
    let authenticatedUserId: string | null = null;
    let authenticatedUserEmail: string | null = null;

    if (authHeader && !isAnonKeyValid) {
      const supabaseUserClient = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, {
        global: { headers: { Authorization: authHeader } },
      });

      const { data: { user }, error: authError } = await supabaseUserClient.auth.getUser();
      if (!authError && user) {
        isUserAuthenticated = true;
        authenticatedUserId = user.id;
        authenticatedUserEmail = user.email ?? null;
      }
    }

    if (!isAnonKeyValid && !isUserAuthenticated) {
      return new Response(
        JSON.stringify({ error: "Unauthorized: Invalid API key or session." }),
        { status: 401, headers: { ...corsHeaders, "Content-Type": "application/json" } }
      );
    }

    const body = await req.json();
    const { action } = body;

    // ########################################################################
    // ACTION: INITIALIZE TRANSACTION
    // ########################################################################
    if (action === "initialize") {
      const { amount, email, purpose, metadata, callback_url } = body;

      if (!amount || amount <= 0) {
        return new Response(
          JSON.stringify({ error: "Invalid payment amount." }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      const userEmail = email || authenticatedUserEmail || "student@plaza.app";
      const userId = authenticatedUserId || metadata?.user_id;
      if (!userId) {
        return new Response(
          JSON.stringify({ error: "Missing user identification." }),
          { status: 400, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      // Generate unique transaction reference
      const cleanPurpose = (purpose || "PAY").toUpperCase().replace(/[^A-Z0-9_]/g, "_");
      const randomSuffix = Math.random().toString(36).substring(2, 8).toUpperCase();
      const reference = `PLZ_${cleanPurpose}_${Date.now()}_${randomSuffix}`;

      // Map purpose to valid transactions type
      let txType = "listing_boost";
      if (purpose === "event_ticket") txType = "event_ticket";
      else if (purpose === "food_order") txType = "food_order";
      else if (purpose === "escrow_hold") txType = "escrow_hold";

      // Insert pending record in public.transactions table (Admin Ledger)
      try {
        await supabaseAdmin.from("transactions").insert({
          id: reference,
          amount: Math.round(amount),
          currency: "NGN",
          status: "pending",
          type: txType,
          buyer_id: userId,
          buyer_name: metadata?.user_name || "Campus Student",
          reference: reference,
          channel: "card",
          metadata: {
            ...(metadata || {}),
            user_email: userEmail,
            purpose: purpose || "general",
          },
          campus_id: metadata?.campus_id || "fulafia",
        });
      } catch (txErr) {
        console.error("Transactions insert error:", txErr);
      }

      // Also insert in legacy payments table if exists
      try {
        await supabaseAdmin.from("payments").insert({
          user_id: userId,
          reference: reference,
          amount: Math.round(amount),
          purpose: purpose || "general",
          metadata: metadata || {},
          status: "pending",
        });
      } catch (_) {}

      // Call Paystack Initialize REST API
      const paystackPayload = {
        email: userEmail,
        amount: Math.round(amount * 100), // In kobo
        reference: reference,
        callback_url: callback_url || "https://plazapro.shop/payment/callback",
        channels: ["card", "bank", "ussd", "qr", "bank_transfer"],
        metadata: {
          ...(metadata || {}),
          user_id: userId,
          purpose: purpose,
          custom_fields: [
            {
              display_name: "Service",
              variable_name: "service",
              value: "Plaza Campus Marketplace",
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

      // Call Paystack Verify API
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
      const purpose = metadata.purpose;
      const userId = metadata.user_id;

      // Update public.transactions table record (Admin Ledger)
      const mappedTxStatus = txStatus === "success" ? "success" : txStatus === "abandoned" ? "abandoned" : "failed";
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

      // Also update legacy payments table if exists
      try {
        await supabaseAdmin
          .from("payments")
          .update({
            status: txStatus,
            channel: channel,
            paid_at: paidAt ? new Date(paidAt).toISOString() : new Date().toISOString(),
          })
          .eq("reference", reference);
      } catch (_) {}

      if (txStatus !== "success") {
        return new Response(
          JSON.stringify({
            isSuccess: false,
            status: txStatus,
            message: `Transaction ${txStatus}.`,
          }),
          { status: 200, headers: { ...corsHeaders, "Content-Type": "application/json" } }
        );
      }

      // ######################################################################
      // FULFILLMENT: EVENT TICKET
      // ######################################################################
      let createdTicket = null;
      if (purpose === "event_ticket" && metadata.event_id) {
        // Prevent duplicate ticket issuance
        const { data: existingTicket } = await supabaseAdmin
          .from("event_tickets")
          .select()
          .eq("payment_reference", reference)
          .maybeSingle();

        if (existingTicket) {
          createdTicket = existingTicket;
        } else {
          // Fetch event details
          const { data: eventData } = await supabaseAdmin
            .from("campus_events")
            .select()
            .eq("id", metadata.event_id)
            .single();

          if (eventData) {
            const randCode = `PLZ-EVT-${1000 + Math.floor(Math.random() * 8999)}`;
            const ticketInsert = {
              event_id: eventData.id,
              event_title: eventData.title,
              venue: eventData.venue,
              event_date: eventData.event_date,
              time_string: eventData.time_string,
              banner_url: eventData.banner_url,
              user_id: userId,
              user_name: metadata.user_name || "Student",
              ticket_type: metadata.ticket_type || "regular",
              price_paid: Math.round(verifyData.data.amount / 100),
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
              // Increment attendees count
              await supabaseAdmin.from("campus_events").update({
                attendees_count: (eventData.attendees_count || 0) + 1,
              }).eq("id", eventData.id);
            }
          }
        }
      }

      // ######################################################################
      // FULFILLMENT: LISTING BUMP / BOOST
      // ######################################################################
      let updatedListing = null;
      if (purpose === "listing_bump" && metadata.listing_id) {
        const bumpDays = parseInt(metadata.bump_days || "7", 10);
        const featuredUntil = new Date(Date.now() + bumpDays * 24 * 60 * 60 * 1000).toISOString();
        const bumpedAt = new Date().toISOString();

        if (metadata.listing_type === "marketplace") {
          const { data: mkt } = await supabaseAdmin
            .from("marketplace_listings")
            .update({
              is_featured: true,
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
              featured_until: featuredUntil,
              bumped_at: bumpedAt,
            })
            .eq("id", metadata.listing_id)
            .select()
            .single();
          updatedListing = hsg;
        }
      }

      return new Response(
        JSON.stringify({
          isSuccess: true,
          status: "success",
          reference: reference,
          ticket: createdTicket,
          listing: updatedListing,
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
