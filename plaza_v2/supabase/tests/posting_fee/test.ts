import { createHmac } from "node:crypto";
const g = globalThis as any;
g.Deno = { env: { get: (k: string) => ({ PAYSTACK_SECRET_KEY: "sk_test_x", SUPABASE_URL: "http://x", SUPABASE_ANON_KEY: "anon", SUPABASE_SERVICE_ROLE_KEY: "service" } as any)[k] } };
let event: any = null, rpcs: any[] = [], rows: any[] = [], sent: any[] = [], startError: any = null, confirmError: any = null, answer = "active";
const table = (t: string) => {
  const q: any = new Proxy({}, { get: (_, k: string) => k === "then" ? (ok: any) => ok({ data: t === "campus_events" ? event : null, error: null }) : (...a: any[]) => { if (k === "insert" || k === "update") rows.push([t, k, a[0]]); return q; } });
  return q;
};
g.createClient = () => ({
  auth: { getUser: async (tok: string) => ({ data: { user: tok === "ada" ? { id: "ada-id", email: "ada@x.co" } : null }, error: null }) },
  from: table,
  rpc: (name: string, args: any) => {
    rpcs.push([name, args]);
    const r = name === "start_boost" ? { data: startError ? null : { amount: 1200, title: "Fan", campus_id: "unilag" }, error: startError }
      : name === "confirm_boost" ? { data: confirmError ? null : "paid", error: confirmError }
      : name === "issue_paid_ticket" ? { data: confirmError ? null : { id: "t1", ticket_code: "PLZ-1" }, error: confirmError }
      : name === "start_posting_fee" ? { data: startError ? null : { amount: 1500, title: "Quiz night", campus_id: "unilag" }, error: startError } : { data: confirmError ? null : answer, error: confirmError };
    return { single: async () => r, then: (ok: any) => ok(r) };
  },
});
g.fetch = async (url: string, o: any) => {
  if (url.endsWith("/initialize")) { sent.push(JSON.parse(o.body)); return Response.json({ status: true, data: { authorization_url: "https://pay", access_code: "c", reference: sent.at(-1).reference } }); }
  return Response.json({ status: true, data: { status: "success", channel: "card", amount: 150000, metadata: sent.at(-1).metadata } });
};
console.error = console.log = ((l) => (...a: any[]) => { if (/^(ok|FAIL|All)/.test(String(a[0]))) l(...a); })(console.log);
await import("./index.ts");
const call = async (body: any, headers: any = { Authorization: "Bearer ada" }) => { const r = await g.handler(new Request("http://x", { method: "POST", headers: { "Content-Type": "application/json", ...headers }, body: typeof body === "string" ? body : JSON.stringify(body) })); return { code: r.status, ...(await r.json()) }; };
let bad = 0;
const ok = (what: string, yes: boolean, got?: any) => { if (!yes) bad++; console.log(`${yes ? "ok  " : "FAIL"} ${what}${yes ? "" : " " + JSON.stringify(got)}`); };
const pay = { action: "initialize", purpose: "posting_fee", amount: 1, quantity: 9, eventId: "dear-event", listingId: "l", metadata: { section: "events", post_id: "p1", event_id: "dear-event", user_id: "someone-else", campus_id: "fulafia", purpose: "event_ticket" } };

let r = await call(pay);
ok("the price comes from the database, not the app", r.code === 200 && sent[0].amount === 150000, sent[0]);
ok("for the signed-in person, once", rpcs[0][1].p_user === "ada-id" && sent[0].metadata.user_id === "ada-id" && sent[0].metadata.quantity === 1, sent[0].metadata);
ok("the same reference is saved and paid", rpcs[0][1].p_reference === sent[0].reference);
ok("it stays a posting fee, whatever the app says", sent[0].metadata.purpose === "posting_fee", sent[0].metadata);
ok("it is in the ledger under the right campus", rows.some(([t, , v]) => t === "transactions" && v.type === "posting_fee" && v.campus_id === "unilag" && v.amount === 1500), rows);
rows = [];
r = await call({ action: "verify", reference: sent[0].reference });
ok("paid: the post goes up", r.isSuccess && r.postStatus === "active" && rpcs.at(-1)[0] === "confirm_posting_fee" && rpcs.at(-1)[1].p_amount === 1500, r);
ok("and no ticket or boost comes with it", !r.ticket && !r.listing && !rows.some(([t]) => ["event_tickets", "listings", "marketplace_listings"].includes(t)), rows);
startError = { code: "P0001", message: "That post is already paid for." }; const n = sent.length;
r = await call(pay);
ok("refused before Paystack is asked, with the reason", r.code === 400 && r.error === startError.message && sent.length === n, r);
startError = { code: "XX000", message: "relation secrets" }; r = await call(pay);
ok("other errors don't show their details", r.code === 400 && !/relation/.test(r.error), r);
startError = null;
ok("not without signing in", (await call(pay, {})).code === 401 && (await call(pay, { apikey: "anon" })).code === 401);
const hook = (sig?: string) => { const b = JSON.stringify({ event: "charge.success", data: { reference: "R1", amount: 150000, metadata: { purpose: "posting_fee" } } }); return call(b, { "x-paystack-signature": sig ?? createHmac("sha512", "sk_test_x").update(b).digest("hex") }); };
r = await hook(); ok("Paystack's own message works too", r.code === 200 && rpcs.at(-1)[1].p_reference === "R1", r);
const m = rpcs.length; r = await hook("00"); ok("a forged one doesn't", r.code === 401 && rpcs.length === m, r);
confirmError = { message: "down" }; ok("database down: Paystack is told to try again", (await hook()).code === 500);
confirmError = null; rows = [];
const boost = { action: "initialize", purpose: "listing_bump", amount: 1, quantity: 5, eventId: "e9", metadata: { section: "services", listing_id: "s1", bump_days: 7, purpose: "event_ticket", campus_id: "fulafia" } };
r = await call(boost); let last = rpcs.at(-1);
ok("a boost of any post, at the admin's price", r.code === 200 && last[0] === "start_boost" && last[1].p_section === "services" && last[1].p_post === "s1" && last[1].p_days === 7 && last[1].p_user === "ada-id" && sent.at(-1).amount === 120000 && sent.at(-1).metadata.purpose === "listing_bump", [last, sent.at(-1)]);
ok("under the right campus", rows.some(([t, , v]) => t === "transactions" && v.type === "listing_boost" && v.campus_id === "unilag" && v.amount === 1200), rows);
rows = []; r = await call({ action: "verify", reference: sent.at(-1).reference });
ok("paid: the database switches it on", r.isSuccess && r.boostStatus === "paid" && rpcs.at(-1)[0] === "confirm_boost" && !rows.some(([t]) => /listings$/.test(t)), [r, rows]);
await call({ ...boost, metadata: { listing_type: "marketplace", listing_id: "m1", bump_days: 3 } }); ok("older apps still work", rpcs.at(-1)[1].p_section === "market");
await call({ ...boost, metadata: { listing_type: "housing", listing_id: "h1" } }); ok("also for lodges", rpcs.at(-1)[1].p_section === "housing");
startError = { code: "P0001", message: "Only a post that is live can be boosted." }; ok("refused with the reason", (await call(boost)).error === startError.message); startError = null;
event = { campus_id: "unilag", regular_price: 2000, vip_price: 0, is_free: false, status: "active", event_date: new Date(Date.now() + 9e7).toISOString(), capacity: 0, attendees_count: 0 };
r = await call({ action: "initialize", purpose: "event_ticket", amount: 1, metadata: { event_id: "e1", ticket_type: "regular", user_name: "Ada" } });
ok("a ticket costs what the event says", r.code === 200 && sent.at(-1).amount === 200000 && sent.at(-1).metadata.campus_id === "unilag", r);
r = await call({ action: "verify", reference: sent.at(-1).reference }); last = rpcs.at(-1);
ok("paid: the ticket comes back", r.ticket?.id === "t1" && last[0] === "issue_paid_ticket" && last[1].p_event === "e1" && last[1].p_user === "ada-id", [r, last]);
const ev = (m: any) => { const b = JSON.stringify({ event: "charge.success", data: { reference: "R2", amount: 5, metadata: m } }); return call(b, { "x-paystack-signature": createHmac("sha512", "sk_test_x").update(b).digest("hex") }); };
confirmError = { message: "down" };
ok("a ticket or boost that fails is asked for again", (await ev({ purpose: "event_ticket", event_id: "e1" })).code === 500 && (await ev({ purpose: "listing_bump" })).code === 500);
if (bad) process.exit(1); console.log("All good");
