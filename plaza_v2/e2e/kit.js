// A browser, the built app, and a pretend Supabase that remembers what the app did.
const { chromium } = require('playwright');
const fs = require('fs'), http = require('http'), path = require('path');

const API = 'api.plazapro.shop';
const uid = n => `00000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const ME = uid(1), YOU = uid(2), CHAT = uid(3), LODGE = uid(4), FRIDGE = uid(100);
const ago = min => new Date(Date.now() - min * 6e4).toISOString();
const W = +(process.env.W || 390);
const csp = JSON.parse(fs.readFileSync(path.join(__dirname, '../../vercel.json'))).headers.flatMap(h => h.headers).find(h => h.key === 'Content-Security-Policy').value;

// app.plazapro.shop: real files, then index.html
function serve(root) {
  const types = { '.js': 'text/javascript', '.html': 'text/html', '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png', '.css': 'text/css', '.svg': 'image/svg+xml', '.otf': 'font/otf', '.ttf': 'font/ttf' };
  const s = http.createServer((q, r) => {
    let f = path.join(root, path.normalize(decodeURIComponent(q.url.split('?')[0])));
    if (!f.startsWith(root) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) f = path.join(root, 'index.html');
    const page = f.endsWith('.html');
    r.writeHead(200, { 'content-type': types[path.extname(f)] || 'application/octet-stream', ...(page ? { 'content-security-policy': csp } : {}) });
    fs.createReadStream(f).pipe(r);
  });
  return new Promise(ok => s.listen(0, '127.0.0.1', () => ok(s)));
}

const day = n => new Date(Date.now() + n * 864e5).toISOString().slice(0, 10);
const sale = (id, x) => ({ id, campus_id: 'fulafia', pickup_day: day(3), area: 'Gandu', note: 'Come with a friend', state: 'live', user_id: YOU, name: 'Test Host', photo: null, verified: true, all_price: null, asks: 0, asked: false, created_at: ago(200), ...x });
const wish = (id, x) => ({ id, section: 'market', campus_id: 'fulafia', what: 'A small fridge', area: 'Gandu', max_price: 50000, note: '', state: 'live', user_id: YOU, name: 'Test Host', photo: null, verified: true, answers: 0, answered: false, chat: null, created_at: ago(120), expires_at: ago(-60 * 24 * 26), ...x });

function world() {
  const item = (n, x = {}) => ({ id: uid(200 + n), seller_id: YOU, title: `Item number ${n}`, description: '', price: 1000 * n, category: 'other', condition: 'used', status: 'active', photos: [], location_text: 'Maraba', campus_id: 'fulafia', created_at: ago(n * 60), ...x });
  const msg = (n, who, content) => ({ id: uid(300 + n), conversation_id: CHAT, sender_id: who, content, is_read: true, media_url: null, media_type: null, created_at: ago(60 - n) });
  return {
    profiles: [{ id: YOU, full_name: 'Test Host', role: 'user', is_verified: true, campus_id: 'fulafia', bio: 'Agent near the main gate', created_at: ago(9e4) }],
    me: { id: ME, full_name: 'Test Student', role: 'user', campus_id: 'fulafia', phone_number: '+2348031234567', is_verified: false, verification_status: 'unverified', created_at: ago(9e4) },
    campuses: [{ id: 'fulafia', name: 'Federal University of Lafia', short_name: 'FULAFIA', city: 'Lafia', state: 'Nasarawa State', is_active: true, latitude: 8.5, longitude: 8.5, meetup_spots: ['Main Library Gate', 'Senate Building'] }],
    listings: [{ id: LODGE, owner_id: YOU, title: 'Clean self-con near gate', description: 'Borehole', rent_amount: 150000, category: 'self_contained', status: 'active', rent_period: 'yearly', photos: [], address: 'Gandu', campus_id: 'fulafia', created_at: ago(30) }],
    marketplace_listings: [item(0, { id: FRIDGE, title: 'Double door fridge', price: 90000, category: 'appliances', condition: 'like_new', location_text: 'Gandu Mosque', created_at: ago(1) }), ...Array.from({ length: 59 }, (_, i) => item(i + 1))],
    conversations: [{ id: CHAT, participant_1: ME, participant_2: YOU, listing_id: FRIDGE, listing_type: 'marketplace', last_message_text: 'Hello', last_message_at: ago(1), created_at: ago(90) }],
    messages: [msg(1, ME, 'Good evening, is it still available?'), msg(2, YOU, 'Yes it is')],
    offers: [], user_kyc: [], blocked_users: [], favorites: [], notifications: [], campus_events: [], roommate_requests: [], campus_services: [], reviews: [],
    checks: [], shared: { mine: false, theirs: null }, calls: [], files: {},
    wanted_posts: [], saved_searches: [], noWanted: false,
    sales: [], noSales: false, takeover: null, friday: { on: false },
    shop: { link: null, whatsapp: null, on: false, opened: 0 }, theirShop: { link: null, on: false },
    // switches a test can flip
    refuseMessages: false, failUploads: 0, failPages: 0, deleteProblem: null, failDelete: false,
  };
}

const b64 = o => Buffer.from(JSON.stringify(o)).toString('base64url');
const PIC = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkqPj/HwAEhwKBv5m1LgAAAABJRU5ErkJggg==', 'base64');

async function open(name, port) {
  const db = world(), ok = [], bad = [], sockets = [];
  const browser = await chromium.launch({ ...(process.env.CHROME ? { executablePath: process.env.CHROME } : {}), args: ['--use-fake-device-for-media-stream', '--use-fake-ui-for-media-stream'] }) /* a pretend microphone */;
  const ctx = await browser.newContext({ viewport: { width: W, height: 844 }, deviceScaleFactor: +(process.env.SCALE || 1) });
  const page = await ctx.newPage();
  page.setDefaultTimeout(6000);
  const errors = [];
  page.on('pageerror', e => errors.push(String(e).slice(0, 200)));
  page.on('console', m => /Content Security|Refused to/.test(m.text()) && errors.push(m.text().slice(0, 200)));

  const exp = Math.floor(Date.now() / 1e3) + 3600;
  const user = { id: ME, aud: 'authenticated', role: 'authenticated', email: 't@test.invalid', app_metadata: {}, user_metadata: { full_name: 'Test Student', campus_id: 'fulafia' }, created_at: ago(9e4), updated_at: ago(9e4) };
  const token = `${b64({ alg: 'HS256', typ: 'JWT' })}.${b64({ sub: ME, role: 'authenticated', exp, aud: 'authenticated' })}.x`;
  await ctx.addInitScript(v => localStorage.getItem('signed-out') || localStorage.setItem('sb-api-auth-token', v), JSON.stringify({ access_token: token, token_type: 'bearer', expires_in: 3600, expires_at: exp, refresh_token: 'r', user }));

  // ── live updates
  const push = (table, type, record) => {
    for (const s of sockets) for (const c of s.subs.filter(c => c.table === table)) {
      const payload = { ids: [c.id], data: { type, schema: 'public', table, commit_timestamp: ago(0), errors: null, record, old_record: { id: record.id }, columns: Object.keys(record).map(k => ({ name: k, type: typeof record[k] === 'boolean' ? 'bool' : 'text' })) } };
      s.ws.send(JSON.stringify(s.arr ? [null, null, c.topic, 'postgres_changes', payload] : { topic: c.topic, event: 'postgres_changes', payload, ref: null }));
    }
  };
  await ctx.routeWebSocket(new RegExp(API.replace(/\./g, '\\.')), ws => {
    const s = { ws, subs: [], arr: false };
    sockets.push(s);
    ws.onMessage(raw => {
      const a = JSON.parse(raw);
      s.arr = Array.isArray(a);
      const [jr, ref, topic, event, pl] = s.arr ? a : [a.join_ref, a.ref, a.topic, a.event, a.payload];
      const pc = (pl?.config?.postgres_changes || []).map((c, i) => ({ ...c, id: s.subs.length + i + 1 }));
      if (event === 'phx_join') s.subs.push(...pc.map(c => ({ ...c, topic })));
      const reply = { status: 'ok', response: { postgres_changes: pc } };
      ws.send(JSON.stringify(s.arr ? [jr, ref, topic, 'phx_reply', reply] : { topic, event: 'phx_reply', payload: reply, ref, join_ref: jr }));
    });
  });
  const say = (who, content, id, reply_to = null) => {
    const m = { id: id || uid(400 + db.messages.length), conversation_id: CHAT, sender_id: who, content, is_read: false, media_url: null, media_type: null, reply_to, created_at: ago(0) };
    db.messages.push(m);
    push('messages', 'INSERT', m);
    return m;
  };

  // ── the database's own functions, as far as the app can tell (the real ones are tested in supabase/tests)
  const no = (message, hint) => ({ status: 400, body: { code: 'P0001', message, hint, details: null } });
  const search = (rows, a, area) => rows.filter(r => a.p_words.toLowerCase().split(/\W+/).filter(Boolean).every(w => `${r.title} ${r.description}`.toLowerCase().includes(w === 'frige' ? 'fridge' : w)) && (area(r) || '').toLowerCase().includes(a.p_area.toLowerCase()));
  const whole = s => { const all = db.marketplace_listings.filter(i => i.sale_id === s.id && ['active', 'sold'].includes(i.status)), up = all.filter(i => i.status === 'active'); return { ...s, left: up.length, sold: all.length - up.length, total: up.reduce((n, i) => n + i.price, 0), photos: up.flatMap(i => i.photos).slice(0, 4), names: up.map(i => i.title).slice(0, 6), items: all }; };
  const rpc = {
    get_my_profile: () => [db.me],
    my_sections: () => db.my_sections || [],
    market_search: a => search(db.marketplace_listings, a, r => r.location_text),
    housing_search: a => search(db.listings, a, r => r.address),
    search_areas: () => ['Gandu Mosque', 'Maraba', 'Modern Market'],
    chat_numbers: () => db.shared,
    my_unread: () => { const n = db.messages.filter(m => m.sender_id !== ME && !m.is_read).length; return n ? { [CHAT]: n } : {}; },
    share_number: a => { db.shared.mine = a.p_on; if (a.p_on) say(ME, 'I shared my phone number with you. Tap the phone at the top to call me.'); },
    make_offer: a => {
      for (const o of db.offers) if (o.status === 'pending' && o.buyer_id === ME) { o.status = 'cancelled'; push('offers', 'UPDATE', o); }
      const m = say(ME, `[OFFER:${a.p_amount}]`), o = { id: uid(500 + db.offers.length), conversation_id: CHAT, listing_id: FRIDGE, buyer_id: ME, seller_id: YOU, amount: a.p_amount, status: 'pending', message_id: m.id, created_at: ago(0) };
      db.offers.push(o); push('offers', 'INSERT', o);
      return o.id;
    },
    answer_offer: a => { const o = db.offers.find(o => o.id === a.p_offer); if (o.status !== 'pending') return no('This offer has already been answered or changed.', 'offer_done'); o.status = a.p_yes ? 'accepted' : 'declined'; push('offers', 'UPDATE', o); say(ME, a.p_yes ? 'I accept your offer.' : 'Sorry, I can’t accept that.'); },
    withdraw_offer: a => { const o = db.offers.find(o => o.id === a.p_offer); o.status = 'cancelled'; push('offers', 'UPDATE', o); },
    block_person: a => { db.blocked_users = db.blocked_users.filter(b => b.blocked_id !== a.p_person); if (a.p_on) db.blocked_users.push({ blocker_id: ME, blocked_id: a.p_person }); },
    shop: a => { const id = a.p === db.shop.link ? ME : a.p, s = id === ME ? db.shop : db.theirShop; return /^[0-9a-f-]{36}$/.test(id) ? { id, link: s.link, whatsapp: s.on } : null; },
    my_shop: () => db.shop,
    set_shop_link: a => { if (a.p_link === 'taken') return no('That name is taken. Try another.', 'link_taken'); db.shop.link = a.p_link; return a.p_link; },
    set_shop_whatsapp: a => { db.shop.whatsapp = a.p_number; db.shop.on = a.p_on; },
    open_whatsapp: () => db.theirShop.on ? '2348090000001' : no("They don't take WhatsApp messages any more. Write to them here on Plaza.", 'whatsapp_off'),
    moving_out: () => db.noSales ? { status: 404, body: { code: 'PGRST202', message: 'no function', hint: null, details: null } } : db.sales.filter(s => s.state === 'live').map(s => ({ ...whole(s), items: undefined })),
    moving_one: a => { const s = db.sales.find(s => s.id === a.p_id); return s && (s.state === 'live' || s.user_id === ME) ? whole(s) : null; },
    my_moving: () => { const s = db.sales.find(s => s.state === 'live' && s.user_id === ME); return s ? whole(s) : null; },
    post_moving: a => {
      if (db.sales.some(s => s.state === 'live' && s.user_id === ME)) return no('You already have a sale up. Add to it, or end it first.', 'post_sale_open');
      const s = sale(uid(600 + db.sales.length), { user_id: ME, name: 'Test Student', pickup_day: a.p_day, area: a.p_area, note: a.p_note, all_price: a.p_all });
      db.sales.push(s);
      a.p_items.forEach((i, n) => db.marketplace_listings.push({ id: uid(620 + n), seller_id: ME, status: 'active', description: '', location_text: a.p_area, campus_id: 'fulafia', created_at: ago(0), sale_id: s.id, ...i }));
      return s.id;
    },
    change_moving: a => { Object.assign(db.sales.find(s => s.id === a.p_id), { pickup_day: a.p_day, area: a.p_area, note: a.p_note, all_price: a.p_all }); },
    end_moving: a => { db.sales.find(s => s.id === a.p_id).state = 'closed'; for (const i of db.marketplace_listings) if (i.sale_id === a.p_id && i.status === 'active') i.status = a.p_left === 'sold' ? 'sold' : a.p_left === 'down' ? 'archived' : 'active'; },
    ask_for_all: a => { const s = db.sales.find(s => s.id === a.p_id); if (!s.asked) { s.asked = true; say(ME, 'I want everything in your moving out sale.'); } return CHAT; },
    lodges_here: a => db.listings.filter(l => l.title.toLowerCase().includes(a.p_words.toLowerCase())).map(l => ({ id: l.id, title: l.title, place: l.address, photo: null })),
    post_takeover: a => { db.takeover = { id: uid(650), title: a.p_title, about: a.p_about, photo: null, price: a.p_price, from: a.p_from, until: a.p_until, address: a.p_address, mine: true, asks_host: !!a.p_lodge, landlord: a.p_lodge ? 'Test Host' : a.p_landlord, owner_id: ME, name: 'Test Student', avatar: null, state: 'waiting' }; return uid(650); },
    takeover: () => db.takeover,
    answer_takeover: a => { db.takeover.state = a.p_yes ? 'live' : 'refused'; },
    set_takeover: a => { db.takeover.state = a.p_up ? 'live' : 'closed'; },
    friday_drop: () => db.friday,
    line_up: a => { const i = db.marketplace_listings.find(i => i.id === a.p_post); if (a.p_price > i.price * .9) return no('Take at least 10% off.', 'drop_off'); db.friday.mine.push({ id: i.id, title: i.title, photo: null, deal: a.p_price, was: i.price, ok: true }); db.friday.waiting++; },
    leave_line: a => { db.friday.mine = db.friday.mine.filter(m => m.id !== a.p_post); db.friday.waiting--; },
    wanted: a => db.noWanted ? { status: 404, body: { code: 'PGRST202', message: 'no function', hint: null, details: null } }
      : db.wanted_posts.filter(w => w.state === 'live' && (!a.p_section || w.section === a.p_section) && (a.p_words || '').toLowerCase().split(/\W+/).filter(Boolean).every(x => `${w.what} ${w.area}`.toLowerCase().includes(x))).slice(+a.p_from || 0, (+a.p_from || 0) + 24),
    wanted_one: a => { const w = db.wanted_posts.find(w => w.id === a.p_id); return w && (w.state === 'live' || w.user_id === ME) ? w : null; },
    my_wanted: () => db.wanted_posts.filter(w => w.user_id === ME),
    post_wanted: a => {
      if (db.wanted_posts.filter(w => w.user_id === ME && w.state === 'live').length >= 3) return no('You can ask for 3 things at a time. Close one first.', 'post_wanted_full');
      const w = wish(uid(700 + db.wanted_posts.length), { user_id: ME, name: 'Test Student', section: a.p_section, what: a.p_what, area: a.p_area, max_price: a.p_max, note: a.p_note, created_at: ago(0) });
      db.wanted_posts.unshift(w); return w.id;
    },
    close_wanted: a => { db.wanted_posts.find(w => w.id === a.p_id).state = 'closed'; },
    answer_wanted: a => { const w = db.wanted_posts.find(w => w.id === a.p_id), i = db.marketplace_listings.find(i => i.id === a.p_post); if (!w.answered) { w.answered = true; w.answers++; w.chat = CHAT; } say(ME, `You asked for “${w.what}”. I have this: ${i.title}, ₦${i.price}.`); return CHAT; },
    save_search: a => {
      if (db.saved_searches.length >= 10) return no('You can keep 10 alerts. Remove one first.', 'search_full');
      const s = { id: uid(800 + db.saved_searches.length), user_id: ME, campus_id: a.p_campus, section: a.p_section, words: a.p_words.toLowerCase().trim(), area: a.p_area, category: a.p_category, condition: a.p_condition, min_price: a.p_min, max_price: a.p_max, fresh: 0, created_at: ago(0) };
      db.saved_searches.unshift(s); return s.id;
    },
    my_post_checks: () => db.checks,
    answer_post_check: a => { if (a.p_id === uid(93)) return no('This post has changed. Refresh and try again.', 'post_gone'); db.checks = db.checks.filter(c => c.id !== a.p_id); },
    delete_problem: () => [{ hint: db.deleteProblem ? 'delete_owed' : null, message: db.deleteProblem }],
    delete_my_account: () => { if (db.failDelete) { db.failDelete = false; return { status: 500, body: { message: 'boom' } }; } },
  };
  const cors = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': '*', 'access-control-expose-headers': '*' };
  const read = (rows, q) => {
    for (const [k, v] of q) {
      if (v === 'not.is.null') { rows = rows.filter(r => r[k] != null); continue; }
      const m = /^(eq|neq|gte|lte|in|is)\.(.*)$/.exec(v);
      if (!m || ['select', 'order', 'limit', 'offset'].includes(k) || k.includes('->')) continue;
      const list = m[2].replace(/^\(|\)$/g, '').split(',').map(x => x.replace(/^"|"$/g, ''));
      rows = rows.filter(r => { const x = r[k]; if (x === undefined) return true; const n = typeof x === 'number' ? [x, +m[2]] : [String(x), m[2]]; return { eq: () => String(x) === m[2], neq: () => String(x) !== m[2], gte: () => n[0] >= n[1], lte: () => n[0] <= n[1], in: () => list.includes(String(x)), is: () => String(x) === m[2] }[m[1]](); });
    }
    const from = +(q.get('offset') || 0);
    return q.has('limit') ? rows.slice(from, from + +q.get('limit')) : rows.slice(from);
  };
  await ctx.route('**/*', async r => {
    const q = r.request(), u = new URL(q.url()), method = q.method();
    if (u.hostname === '127.0.0.1') return r.continue();
    if (u.hostname !== API) return r.abort();
    if (method === 'OPTIONS') return r.fulfill({ status: 204, headers: cors });
    const send = (body, status = 200) => body === undefined ? r.fulfill({ status: 204, headers: cors }) : r.fulfill({ status, headers: { ...cors, 'content-type': 'application/json' }, body: JSON.stringify(body) });
    const last = u.pathname.split('/').pop(), one = (q.headers().accept || '').includes('pgrst.object');
    if (u.pathname.startsWith('/storage/')) {
      const file = u.pathname.replace(/^.*\/(chat-media|verification-docs)\//, '$1/');
      if (u.pathname.includes('/object/sign/') && method === 'POST') return db.files[file] ? send({ signedURL: `/object/sign/${file}?token=t` }) : send({ statusCode: '404', error: 'not_found', message: 'Object not found' }, 400);
      if (u.pathname.includes('/object/list/')) return send([]);
      if (method === 'GET') return r.fulfill({ headers: { ...cors, 'content-type': 'image/png' }, body: PIC });
      if (db.failUploads-- > 0) return r.abort();
      db.files[file] = (q.postDataBuffer() || '').length;
      return send({ Key: file, Id: file });
    }
    if (u.pathname === '/auth/v1/user') return send(user);
    if (u.pathname.startsWith('/auth/')) return send(undefined);
    if (u.pathname.includes('/rpc/')) {
      const a = method === 'GET' ? Object.fromEntries(u.searchParams) : JSON.parse(q.postData() || '{}');
      if (!rpc[last]) return send([]);
      if (method !== 'GET' && !/^(get_|my_|shop$|chat_numbers|delete_problem)/.test(last)) db.calls.push([last, a]);
      const x = rpc[last](a);
      if (x?.status) return send(x.body, x.status);
      return send(last.endsWith('_search') ? read(x, u.searchParams) : x);
    }
    if (method === 'POST' || method === 'PATCH') {
      const x = JSON.parse(q.postData() || '{}');
      db.calls.push([method, last, x]);
      if (last === 'messages' && method === 'POST') {
        if (db.refuseMessages) return send(no("You can't contact this person.", 'blocked').body, 400);
        if (db.messages.some(m => m.id === x.id)) return send({ code: '23505', message: 'duplicate key', hint: null, details: null }, 409);
        say(ME, x.content, x.id, x.reply_to);
      }
      if (last === 'saved_searches' && method === 'PATCH') for (const s of db.saved_searches) if (`eq.${s.id}` === u.searchParams.get('id')) Object.assign(s, x);
      if (last === 'messages' && method === 'PATCH') for (const m of db.messages) if (m.sender_id !== ME) m.is_read = true;
      return send(undefined);
    }
    if (method === 'DELETE' && last === 'saved_searches') db.saved_searches = db.saved_searches.filter(s => `eq.${s.id}` !== u.searchParams.get('id'));
    if (method !== 'GET') return send(undefined);
    if (last === 'marketplace_listings' && u.searchParams.get('offset') > 0 && db.failPages-- > 0) return r.abort();
    const rows = read(db[last] || [], u.searchParams);
    return one ? (rows[0] ? send(rows[0]) : send({ code: 'PGRST116', message: 'no rows', hint: null, details: null }, 406)) : send(rows);
  });

  // ── what a person does
  const wait = ms => page.waitForTimeout(ms);
  const text = () => page.evaluate(() => { let o = ''; const f = r => r.querySelectorAll('*').forEach(e => { if (/^(script|style|symbol)$/i.test(e.tagName)) return; o += ` ${e.getAttribute('aria-label') || ''} ${[...e.childNodes].map(n => n.nodeType === 3 ? n.data : '').join(' ')}`; if (e.shadowRoot) f(e.shadowRoot); }); f(document); return o; });
  const until = async (test, ms = 6000) => { const end = Date.now() + ms; for (;;) { if (await test()) return true; if (Date.now() > end) return false; await wait(120); } };
  const t = {
    db, page, say, push, home: `http://127.0.0.1:${port}`, wait, text, until,
    go: async u => { await page.goto(`http://127.0.0.1:${port}${u}`); await page.waitForSelector('flt-semantics-placeholder', { state: 'attached', timeout: 30000 }); await page.evaluate(() => document.querySelector('flt-semantics-placeholder').click()); await wait(1800); },
    button: n => page.getByRole('button', { name: n }).first(),
    // Flutter leaves empty stand-ins for boxes on the page behind, so only count those with a size
    box: (n = 0) => page.locator('input:not([style*="width: 0px"]), textarea:not([style*="width: 0px"])').filter({ visible: true }).nth(n),
    tap: async l => { await l.waitFor({ state: 'attached' }); await wait(80); const b = await l.boundingBox(); await page.mouse.click(b.x + b.width / 2, b.y + b.height / 2); await wait(500); },
    type: async (l, s) => { await t.tap(l); await page.keyboard.type(s, { delay: 15 }); await wait(300); },
    sees: async (what, re) => t.ok(what, await until(async () => re.test(await text())), (await text()).slice(-500)),
    gone: async (what, re) => t.ok(what, await until(async () => !re.test(await text())), (await text()).slice(-500)),
    calls: n => db.calls.filter(c => c[0] === n || (c[0] === 'POST' && c[1] === n)),
    ok: (what, good, more = '') => (good ? ok : bad).push(good ? what : `${what}  ${typeof more === 'string' ? more : JSON.stringify(more)}`.slice(0, 700)),
    shot: n => page.screenshot({ path: path.join(__dirname, 'shots', `${name}-${W}-${n}.png`) }),
  };
  const finish = async () => {
    t.ok('fits the screen', !await page.evaluate(() => document.documentElement.scrollWidth > innerWidth + 1));
    t.ok('no page errors', !errors.length, errors);
  };
  return { t, ok, bad, finish, close: () => browser.close() };
}

module.exports = { serve, open, uid, ago, ME, YOU, CHAT, LODGE, FRIDGE, W, PIC, wish, sale, day };
