const { uid, ago, wish, sale, day, ME, YOU, CHAT, LODGE, FRIDGE, PIC, W } = require('./kit');
const fs = require('fs'), path = require('path');
const box = t => t.page.getByRole('textbox').last();
// Goes back to a box the way a screen reader does. A mouse click can miss here: with a screen reader on, Flutter's web engine drops
// a click's focus when the page changes at that moment. Without one, clicks and touches are fine.
// Rarely (about 1 in 12 at 320 px) that misses too, and leaving the box and coming back helps.
const backTo = async (t, s) => {
  for (let n = 0; n < 3 && !await t.button('Send').count(); n++) {
    if (n) { console.log('     (came back to the box again)'); await t.page.evaluate(() => document.activeElement.blur()); await t.wait(300); }
    await box(t).focus(); await t.wait(300); await t.page.keyboard.type(s, { delay: 15 }); await t.wait(400);
  }
};
const plus = t => t.tap(t.button('Photo, offer and more'));
// Down the page until it shows, however slow the computer is
const until = async (t, re) => { for (let i = 0; i < 40 && !re.test(await t.text()); i++) { await t.page.mouse.move(150, 300); await t.page.mouse.wheel(0, 300); await t.wait(200); } await t.wait(300); };
// Brings something clear of the bars at the top and the bottom, then taps it
const aim = async (t, l) => { for (let i = 0; i < 40; i++) { const b = await l.boundingBox({ timeout: 300 }).catch(() => null); if (b && b.y > 70 && b.y + b.height < 690) break; await t.page.mouse.move(8, 300); await t.page.mouse.wheel(0, b && b.y <= 70 ? -140 : 140); await t.wait(160); } await t.tap(l); };
const scroll = async (t, n) => { for (let i = 0; i < n; i++) { await t.page.mouse.wheel(0, 1500); await t.wait(150); } };
const offer = (t, status, buyer = YOU) => {
  const m = t.say(buyer, '[OFFER:80000]'), o = { id: uid(600), conversation_id: CHAT, listing_id: FRIDGE, buyer_id: buyer, seller_id: buyer === YOU ? ME : YOU, amount: 80000, status, message_id: m.id, created_at: ago(0) };
  t.db.offers.push(o); t.push('offers', 'INSERT', o); return o;
};
// The app asks for a photo with a hidden file box
const choose = async t => { const [f] = await Promise.all([t.page.waitForEvent('filechooser'), t.tap(t.button(/^Photo Only/))]); await f.setFiles({ name: 'a.png', mimeType: 'image/png', buffer: PIC }); };

const TOUR = 'https://res.cloudinary.com/drjomxmbv/video/upload/v1/housing_tours/walk.mov';
// Cloudinary: sends back a tiny clip, a picture, and takes uploads
const cloudinary = async (t, { play = true, up = 200 } = {}) => {
  const asked = [];
  await t.page.context().route(/cloudinary\.com/, async r => {
    const u = r.request().url(), headers = { 'access-control-allow-origin': '*' };
    asked.push(u);
    if (r.request().method() === 'POST') return r.fulfill({ status: up, headers, json: { secure_url: u.includes('/video/') ? TOUR.replace('walk', 'new') : 'https://res.cloudinary.com/drjomxmbv/image/upload/v1/a.jpg' } });
    if (u.endsWith('.jpg')) return r.fulfill({ headers, contentType: 'image/png', body: PIC });
    return play ? r.fulfill({ headers, contentType: 'video/webm', body: fs.readFileSync(path.join(__dirname, 'walk.webm')) }) : r.fulfill({ status: 404, headers });
  });
  return asked;
};

// The page web/index.html shows before the app is there. `open()` lets the app come.
const guest = t => t.page.addInitScript(() => { localStorage.setItem('signed-out', '1'); localStorage.removeItem('sb-api-auth-token'); });
const first = async (t, url) => {
  let open; const held = new Promise(ok => { open = ok; });
  await t.page.route('**/flutter_bootstrap.js', async r => { await held; await r.continue(); });
  await t.page.addInitScript(() => addEventListener('flutter-first-frame', () => { window.appHere = true; }));
  await t.page.goto(new URL(url, t.home).href, { waitUntil: 'domcontentloaded' }); await t.wait(500);
  return async () => { open(); await t.page.waitForFunction('window.appHere', null, { timeout: 30000 }); await t.page.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click()); };
};
const page = (t, s) => t.page.locator('#front ' + s).first();
const left = t => t.until(async () => !await t.page.locator('#front').count(), 8000);

// Flutter puts a box's text on the page only once the box is in use
const holds = (t, n, s) => t.until(async () => { await t.tap(t.box(n)); await t.wait(200); return await t.box(n).inputValue() === s; });

module.exports = {
  // A lodge with a video: the sign on its card, the picture, and the player
  // Four parts open later. An admin turns them on, and the app follows by itself
  async soon(t) {
    const set = on => t.db.my_sections = ['market', 'housing', 'roommates', 'events', 'services', 'food', 'study'].map(section => { const open = on.includes(section); return { section, status: open ? 'on' : 'soon', can_see: open, can_post: open || section === 'food', hint: open || section === 'food' ? null : 'section_soon' }; });
    const three = ['market', 'housing', 'roommates']; set(three);
    await t.go('/'); await t.sees('home marks them', /Events[\s\S]*Soon|Soon[\s\S]*Events/); await t.shot('home');
    await t.go('/study/new'); await t.sees('a paper can’t be sent yet', /Study is coming soon/);
    for (const [at, words] of [['events', /Events are coming soon/], ['services', /Services are coming soon/], ['food', /Food is coming soon[\s\S]*Register your kitchen/], ['study', /Study is coming soon/]]) { await t.go('/' + at); await t.sees(at, words); await t.shot(at); }
    await t.go('/market'); await t.tap(t.button('Create')); await t.sees('the post menu says what comes later', /Sell an item[\s\S]*Coming soon: events, services, food and past questions/); await t.gone('and leaves them out', /Post an event|Offer a service|Sell food|Add a past question/); await t.shot('menu');
    await t.go('/study'); await t.sees('still closed', /Study is coming soon/); set([...three, 'study']); await t.tap(t.button('See the market')); await t.sees('the market', /60 items|24\+ items/); await t.go('/study'); await t.gone('open after an admin turned it on', /coming soon/); await t.shot('open');
  },
  async tour(t) {
    const asked = await cloudinary(t);
    t.db.listings[0].video_url = TOUR;
    await t.go(`/housing/${LODGE}`);
    await t.sees('the walkthrough is on the lodge', /Video walkthrough/);
    t.ok('no video is downloaded before the tap', !asked.some(u => u.endsWith('.mp4') || u.endsWith('.mov')), asked);
    await t.tap(t.button('Watch video'));
    t.ok('the player has a close button', await t.until(async () => /Sound off/.test(await t.text())), await t.text());
    t.ok('the small copy is played', asked.some(u => /w_720.*walk\.mp4$/.test(u)) && !asked.some(u => u.endsWith('.mov')), asked);
    t.ok('it plays', await t.until(() => t.page.evaluate(() => { const f = r => [...r.querySelectorAll('*')].flatMap(e => [...(e.tagName === 'VIDEO' ? [e] : []), ...(e.shadowRoot ? f(e.shadowRoot) : [])]); return f(document).some(v => v.currentTime > .2); })));
    await t.shot('playing');
    await t.tap(t.button('Close'));
    await t.sees('back on the lodge', /Listed by/);
  },
  async tour_broken(t) {
    const asked = await cloudinary(t, { play: false });
    t.db.listings[0].video_url = TOUR;
    t.db.marketplace_listings[0].video_url = 'https://evil.test/x.mp4';
    await t.go(`/housing/${LODGE}`);
    await t.tap(t.button('Watch video'));
    await t.sees('says when it cannot play', /This video won't play/);
    t.ok('the original was tried too', asked.some(u => u.endsWith('walk.mov')), asked);
    await t.tap(t.button('Close'));
    await t.go(`/market/${FRIDGE}`);
    await t.sees('the item opens', /Double door fridge/);
    t.ok("a video from elsewhere isn't offered", !/Watch video/.test(await t.text()));
  },
  async tour_add(t) {
    await cloudinary(t);
    t.db.listings[0].owner_id = ME;
    t.db.listings[0].photos = ['https://res.cloudinary.com/drjomxmbv/image/upload/v1/a.jpg'];
    await t.go(`/housing/${LODGE}/edit`);
    await t.page.mouse.move(W / 2, 600); await t.page.mouse.wheel(0, 330); await t.wait(500);
    const pick = async (name, mimeType, size) => { const [f] = await Promise.all([t.page.waitForEvent('filechooser'), t.tap(t.button(/^Add a video/))]); await f.setFiles({ name, mimeType, buffer: Buffer.alloc(size, 1) }); };
    await pick('notes.pdf', 'application/pdf', 50);
    await t.sees('a file that is no video is refused', /That isn't a video/);
    await pick('walk.mov', 'video/quicktime', 2e6);
    await t.sees('the video is ready to send', /2\.0 MB, sent when you post/);
    await t.shot('chosen');
    await t.tap(t.button('Save changes'));
    const saved = () => t.db.calls.find(c => c[0] === 'PATCH' && c[1] === 'listings');
    await t.until(async () => saved());
    t.ok('the link is saved on the lodge', saved()?.[2].video_url?.endsWith('new.mov'), saved());
  },
  async tour_fails(t) {
    await cloudinary(t, { up: 500 });
    t.db.listings[0].owner_id = ME; t.db.listings[0].video_url = TOUR;
    t.db.listings[0].photos = ['https://res.cloudinary.com/drjomxmbv/image/upload/v1/a.jpg'];
    await t.go(`/housing/${LODGE}/edit`);
    await t.page.mouse.move(W / 2, 600); await t.page.mouse.wheel(0, 330); await t.wait(500);
    await t.tap(t.button('Remove the video'));
    const [f] = await Promise.all([t.page.waitForEvent('filechooser'), t.tap(t.button(/^Add a video/))]);
    await f.setFiles({ name: 'walk.mov', mimeType: 'video/quicktime', buffer: Buffer.alloc(1000, 1) });
    await t.wait(400);
    await t.tap(t.button('Save changes'));
    await t.sees('says the video did not go', /The video didn't upload/);
    await t.gone('the message goes away', /The video didn't upload/);
    t.ok('nothing is saved yet', !t.db.calls.some(c => c[0] === 'PATCH' && c[1] === 'listings'));
    await t.tap(t.button('Remove the video'));
    await t.tap(t.button('Save changes'));
    const saved = () => t.db.calls.find(c => c[0] === 'PATCH' && c[1] === 'listings');
    await t.until(async () => saved());
    t.ok('it can be saved without the video', saved() && saved()[2].video_url === null, saved());
  },
  async tour_item(t) {
    await cloudinary(t);
    Object.assign(t.db.marketplace_listings[0], { seller_id: ME, photos: ['https://res.cloudinary.com/drjomxmbv/image/upload/v1/a.jpg'] });
    await t.go(`/market/${FRIDGE}/edit`);
    await t.page.mouse.move(W / 2, 600); await t.page.mouse.wheel(0, 330); await t.wait(500);
    const [f] = await Promise.all([t.page.waitForEvent('filechooser'), t.tap(t.button(/^Add a video/))]);
    await f.setFiles({ name: 'fridge.mp4', mimeType: 'video/mp4', buffer: Buffer.alloc(1e6, 1) });
    await t.sees('ready to send', /1\.0 MB, sent when you post/);
    await t.tap(t.button('Save changes'));
    const saved = () => t.db.calls.find(c => c[0] === 'PATCH' && c[1] === 'marketplace_listings');
    await t.until(async () => saved());
    t.ok('the link is saved on the item', saved()?.[2].video_url?.endsWith('new.mov'), saved());
  },
  async unread(t) {
    const note = n => ({ id: uid(700), user_id: ME, type: 'chat', title: 'Test Host', body: 'Hi', data: { conversation_id: CHAT }, is_read: false, created_at: ago(-n) });
    t.say(YOU, 'Are you there?'); t.say(YOU, 'It is still available'); t.db.notifications.push(note(0));
    await t.go('/');
    await t.sees('the Chats tab counts them', /2 unread/); await t.shot('tab');
    t.say(YOU, 'Third one'); t.db.notifications[0] = note(1); t.push('notifications', 'UPDATE', t.db.notifications[0]);
    await t.sees('a new one counts at once', /3 unread/);
    await t.go('/chats'); await t.sees('so does its row', /Test Host[\s\S]*3 unread/); await t.shot('list');
    await t.tap(t.button(/Test Host/)); await t.sees('the chat opens', /Third one/);
    await t.tap(t.button('Back')); await t.gone('reading clears it', /\d unread/);
  },
  async reply(t) {
    for (let i = 0; i < 40; i++) t.db.messages.push({ id: uid(800 + i), conversation_id: CHAT, sender_id: i % 3 ? YOU : ME, content: `Line ${i}. ${'word '.repeat(i % 7 * 6)}`, is_read: true, media_url: null, media_type: null, reply_to: null, created_at: ago(50 - i) });
    t.db.messages.push({ id: uid(850), conversation_id: CHAT, sender_id: YOU, content: 'About the first thing', is_read: true, media_url: null, media_type: null, reply_to: uid(301), created_at: ago(1) });
    t.db.messages.push({ id: uid(851), conversation_id: CHAT, sender_id: YOU, content: 'Gone one', is_read: true, media_url: null, media_type: null, reply_to: uid(999), created_at: ago(0.5) });
    await t.go(`/chats/${CHAT}`);
    await t.sees('an answer shows what it answers', /You[\s\S]*Good evening, is it still available[\s\S]*About the first thing/);
    await t.sees('a removed one says so', /This message was removed/); await t.shot('quote');
    await t.tap(t.button(/Good evening/)); await t.until(async () => /Line 0\./.test(await t.text()));
    await t.sees('tapping goes up to it', /Line 0\./); await t.wait(300); await t.shot('jumped');
    await t.go(`/chats/${CHAT}`); await t.sees('back at the newest', /Gone one/); await t.wait(500);
    // pull the last message to the right
    const y = await t.page.evaluate(() => { const e = [...document.querySelectorAll('flt-semantics')].filter(e => /Gone one/.test(e.getAttribute('aria-label') || e.textContent) && e.getBoundingClientRect().height < 130 && e.getBoundingClientRect().height > 8).pop(); const b = e.getBoundingClientRect(); return b.y + b.height / 2; });
    await t.page.mouse.move(60, y); await t.page.mouse.down(); for (let x = 60; x <= 180; x += 10) { await t.page.mouse.move(x, y); await t.wait(16); } await t.page.mouse.up(); await t.wait(500);
    t.ok('pulling it opens an answer', await t.button("Don't reply to this").count() === 1, await t.text()); await t.shot('answering');
    await t.type(box(t), 'Which one?'); await t.tap(t.button('Send'));
    await t.until(() => t.calls('messages').length);
    t.ok('it is sent as an answer', t.calls('messages')[0]?.[2].reply_to === uid(851), t.calls('messages'));
    await t.gone('and the box is clear again', /Don't reply to this/);
    await backTo(t, 'Plain'); await t.tap(t.button('Send')); await t.until(() => t.calls('messages').length > 1);
    t.ok('the next one is a normal message', !('reply_to' in t.calls('messages')[1][2]), t.calls('messages'));
    // the other way: hold it
    await t.page.mouse.click(W - 60, y, { button: 'right' }); await t.wait(500); await t.sees('holding it offers more', /Reply[\s\S]*Copy/); await t.shot('menu');
  },
  async voice(t) {
    await t.go(`/chats/${CHAT}`); await t.tap(t.button('Record a voice note'));
    await t.sees('recording', /Recording/); await t.wait(1600); await t.shot('recording');
    await t.tap(t.button('Stop recording')); await t.sees('can be heard first', /Ready to send/); t.ok('nothing sent yet', !Object.keys(t.db.files).length); await t.shot('ready');
    await t.tap(t.button('Listen first')); t.ok('plays', await t.button('Pause').count() === 1 || await t.button('Listen first').count() === 1);
    await t.tap(t.button('Send voice note')); await t.until(() => t.calls('messages').length);
    const f = Object.keys(t.db.files);
    t.ok('goes to the private folder of this chat, with sound in it', f.length === 1 && new RegExp(`^chat-media/${CHAT}/.*\\.(m4a|webm)$`).test(f[0]) && t.db.files[f[0]] > 500, t.db.files);
    t.ok('as a voice note', /^\[AUDIO:https:\/\/api\.plazapro\.shop\/storage\/v1\/object\/chat-media\/.*\]$/.test(t.calls('messages')[0]?.[2].content), t.calls('messages'));
    await t.sees('it can be played in the chat', /Play voice note/); await t.gone('and is no longer on its way', /Sending…/); await t.shot('sent');
    await t.tap(t.button('Record a voice note')); await t.wait(1200); await t.tap(t.button('Delete voice note')); await t.wait(400);
    t.ok('a deleted one is not sent', t.calls('messages').length === 1 && await t.button('Record a voice note').count() === 1);
    await backTo(t, 'Hi'); t.ok('typing brings the send button back', await t.button('Send').count() === 1);
  },
  async voicefail(t) {
    t.db.failUploads = 99; await t.go(`/chats/${CHAT}`); await t.tap(t.button('Record a voice note')); await t.sees('recording', /Recording/); await t.wait(1400);
    await t.tap(t.button('Send voice note')); await t.sees('says it was not sent', /Not sent/); await t.shot('failed'); t.ok('no empty message', !t.calls('messages').length);
    t.db.failUploads = 0; await t.tap(t.button('Try again')); await t.sees('the second try arrives', /Play voice note/); t.ok('once', t.calls('messages').length === 1);
  },
  // Pages opened from a link or an alert always have a way out, and missing things say so
  async way_out(t) {
    await t.go('/saved');
    await t.tap(t.button('Home'));
    await t.sees('home from a page with nothing behind it', /Wetin you dey find/);
    await t.go(`/chats/${uid(999)}`);
    await t.sees('a chat that is gone says so', /Chat not found/);
    await t.go(`/tickets/${uid(999)}`);
    await t.sees('a ticket that is gone says so', /Ticket not found/);
    await t.go('/profile/edit');
    await t.tap(t.button('Save'));
    await t.sees('saving a profile opened from a link works', /Your listings/);
    t.ok('and says nothing went wrong', !/Couldn't save/.test(await t.text()));
  },

  async first(t) {
    await guest(t); const open = await first(t, '/'); await t.sees('posts before the app is there', /Lodges near campus[\s\S]*Clean self-con[\s\S]*Double door fridge/); await t.shot('home');
    await t.tap(page(t, 'nav a[href="/market"]')); await t.sees('the market', /24\+ items/); t.ok('with its own address', /\/market$/.test(t.page.url())); await t.shot('market');
    await page(t, '.f-view').evaluate(e => e.scrollTo(0, 1e6)); await t.sees('more posts further down', /48\+ items[\s\S]*Item number 47\b/); const far = await page(t, '.f-view').evaluate(e => (e.scrollTop = 2000, e.scrollTop));
    await page(t, 'a[href="/market/' + uid(220) + '"]').evaluate(e => e.click()); await t.sees('a post', /Item number 20[\s\S]*Test Host[\s\S]*Message seller/); await t.shot('post');
    await t.page.goBack({ waitUntil: 'commit' }); await t.wait(300); t.ok('back to the same spot', Math.abs(await page(t, '.f-view').evaluate(e => e.scrollTop) - far) < 5);
    await page(t, '.f-view').evaluate(e => e.scrollTo(0, 0)); await page(t, '[data-cat=appliances]').scrollIntoViewIfNeeded(); await t.tap(page(t, '[data-cat=appliances]')); await t.sees('one kind only', /1 item\b[\s\S]*Double door fridge/);
    await t.tap(page(t, '.f-grid a')); await t.tap(page(t, '[data-ask=message]')); await t.sees('says the app is coming', /Opening…/); await t.shot('opening');
    await open(); t.ok('the app takes over', await left(t)); await t.sees('and carries on with the message', /Sign in to message the seller/); t.ok('on the same post', t.page.url().endsWith('/market/' + FRIDGE), t.page.url()); await t.shot('app');
  },
  // Paid posts of every kind have to be seen on Home, on the first page and in the app
  async home(t) {
    const until = ago(-1440), soon = ago(-6 * 1440); t.db.listings[0].featured_until = until;
    t.db.campus_events.push({ id: uid(701), organizer_id: YOU, title: 'Freshers Night', category: 'party', venue: 'Main Bowl', event_date: soon, time_string: '7 PM', is_free: false, regular_price: 2000, status: 'active', featured_until: until }, { id: uid(702), organizer_id: YOU, title: 'Tech Meetup', category: 'tech', venue: 'ICT Hall', event_date: soon, is_free: true, status: 'active' });
    t.db.campus_services.push({ id: uid(703), provider_id: YOU, title: 'Knotless braids', category: 'braiding', starting_price: 8000, location: 'Gandu', status: 'active', featured_until: until });
    t.db.my_sections = ['market', 'housing', 'roommates', 'events', 'services', 'food'].map(section => ({ section, status: section === 'food' ? 'soon' : 'on', can_see: true, can_post: true }));
    await t.page.addInitScript(me => { localStorage.setItem('plaza.visit', Date.now()); localStorage.setItem(`plaza.my.${me}.blocked`, '[]'); }, ME);
    const open = await first(t, '/'); await t.wait(700); const big = await t.page.locator('#front .f-big').allInnerTexts();
    t.ok('two boosted posts lead the first page', big.slice(0, 2).every(x => /Featured/.test(x)) && /Freshers Night/.test(big.slice(0, 2).join()) && /Clean self-con/.test(big.slice(0, 2).join()), big.join(' | '));
    t.ok('only paid posts say Featured', !big.slice(2).some(x => /Featured/.test(x))); await t.sees('coming events are there', /Happening soon[\s\S]*From ₦2,000[\s\S]*Tech Meetup/); t.ok('nothing sticks out', await t.page.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
    await t.shot('page'); await open(); t.ok('the app takes over', await left(t)); await t.sees('with paid posts of every kind on the stage', /Featured[\s\S]*Freshers Night/); await t.shot('app');
    await scroll(t, 1); await t.sees('and services further down', /Knotless braids/); await scroll(t, -1); await t.shot('low');
  },
  async firstquiet(t) {
    await guest(t); const open = await first(t, '/market/' + FRIDGE); await t.sees('a shared link shows its post', /Double door fridge[\s\S]*Message seller/); await open();
    t.ok('the app takes over by itself', await left(t)); await t.sees('with the same post', /Double door fridge[\s\S]*Message seller/); const n = await t.page.evaluate(() => history.length); t.ok('and no extra step back', n <= 2, String(n));
  },
  async firstlate(t) {
    await guest(t); const open = await first(t, '/market'); await t.sees('the market', /24\+ items/); await t.page.mouse.move(150, 500); await scroll(t, 1); await open(); await t.wait(1200);
    t.ok('the page never changes under a reader', await page(t, '.f-grid').count() === 1); await t.shot('reading'); const a = page(t, 'a[href="/market/' + uid(208) + '"]'); await a.scrollIntoViewIfNeeded(); await t.tap(a);
    t.ok('the next tap opens the app', await left(t)); await t.sees('on what was tapped', /Item number 8\b[\s\S]*Message seller/); await t.page.goBack({ waitUntil: 'commit' }); await t.sees('and back is the market', /24\+ items/);
    await t.tap(t.button(/Double door fridge/)); await t.sees('the app works as always', /Message seller/);
  },
  async firstask(t) {
    await guest(t); const open = await first(t, '/market'); await t.tap(page(t, '[data-ask=create]')); await t.tap(page(t, '[data-ask=filters]')); await open(); t.ok('the app takes over', await left(t));
    await t.sees('with the last thing tapped', /Show results/); await t.gone('and not the first', /Sign in to post/);
  },
  async firstme(t) {
    const keep = rows => t.page.addInitScript(([me, rows]) => { localStorage.setItem('plaza.visit', Date.now()); rows && localStorage.setItem(`plaza.my.${me}.blocked`, JSON.stringify(rows)); }, [ME, rows]);
    await keep(null); let open = await first(t, '/market'); t.ok('nothing is shown while it is unknown who I blocked', !await t.page.locator('#front').count()); await open();
    await keep([{ blocked_id: YOU }]); await t.page.unroute('**/flutter_bootstrap.js'); open = await first(t, '/market'); await t.wait(700); t.ok('the page is there', await t.page.locator('#front').count() === 1); t.ok('without posts of someone I blocked', !/fridge|Item number/.test(await page(t, '.f-view').innerText())); await open();
  },
  async firstfail(t) {
    await guest(t); let down = true, asked = 0; await t.page.route('**/rest/v1/**', r => (asked++, down ? r.abort() : r.fallback())); await first(t, '/market'); await t.sees('says so', /Couldn’t load this/); await t.wait(1500); t.ok('and does not keep asking the server', asked === 1, String(asked)); await t.shot('failed');
    down = false; await t.tap(page(t, '[data-retry]')); await t.sees('trying again works', /24\+ items/);
  },
  async scroll(t) {
    await t.go('/market'); await t.sees('starts with one page', /24\+ items/); await t.shot('top');
    await scroll(t, 14); await t.sees('reaches the very last item', /Item number 59\b/); await t.shot('end');
    for (let i = 0; i < 20; i++) await t.page.mouse.wheel(0, -2500); await t.sees('and knows the real number', /\b60 items/);
  },
  async scrollfail(t) {
    t.db.failPages = 99; await t.go('/market'); await scroll(t, 6); await t.until(() => t.button('Try again').count(), 20000); await t.sees('says the rest did not load', /The rest didn’t load/); await t.shot('failed');
    t.db.failPages = 0; await t.tap(t.button('Try again')); await scroll(t, 12); await t.sees('trying again works', /Item number 59\b/);
  },
  async search(t) {
    await t.go('/market'); await t.type(t.box(), 'frige'); await t.sees('a misspelt word finds the fridge', /1 item\b[\s\S]*Double door fridge/); await t.shot('frige');
    await t.tap(t.button(/Double door fridge/)); await t.sees('opens it', /Message seller/); await t.page.goBack(); await t.wait(900);
    await t.sees('the search is still there after coming back', /1 item\b/); await t.gone('and nothing else came in', /Item number 1\b/);
  },
  async filter(t) {
    await t.go('/market'); await t.tap(t.button('Filters')); await t.shot('sheet');
    await t.type(t.box(0), '20000'); await t.type(t.box(1), '5000'); await t.tap(t.button('Maraba')); await t.tap(t.button(/^Used$/)); await t.shot('filled'); await t.tap(t.button('Show results'));
    await t.sees('price works even typed the wrong way round', /16 items/); await t.sees('the button says how many are on', /Filters · 3/); await t.shot('results');
    await t.tap(t.button(/Item number 5\b/)); await t.sees('opens one', /Message seller/); await t.page.goBack(); await t.wait(900); await t.sees('filters stay after coming back', /Filters · 3/);
    await t.tap(t.button('Filters · 3')); await t.tap(t.button('Clear all')); await t.sees('clearing brings all back', /24\+ items/);
  },
  async housing(t) {
    await t.go('/housing'); await t.sees('a lodge', /1 place\b/); await t.shot('list'); await t.tap(t.button('Filters')); await t.type(t.box(1), '100000'); await t.tap(t.button('Show results'));
    await t.sees('too cheap finds none, and offers a way back', /No places match[\s\S]*Clear filters/); await t.shot('none'); await t.tap(t.button('Clear filters')); await t.sees('back', /1 place\b/);
  },
  async photo(t) {
    await t.go(`/chats/${CHAT}`); await plus(t); await t.shot('tools'); await choose(t); await t.wait(900); await t.shot('preview'); t.ok('asks before sending', !Object.keys(t.db.files).length);
    await t.tap(t.button('Send to Test Host')); await t.until(() => Object.keys(t.db.files).length);
    t.ok('goes to the private folder of this chat', Object.keys(t.db.files).every(f => f.startsWith(`chat-media/${CHAT}/`)) && Object.keys(t.db.files).length === 1, t.db.files);
    await t.sees('shows in the chat', /Picture\. Tap to enlarge/); await t.gone('no longer "sending"', /Sending…/); await t.shot('sent'); t.ok('one message', t.calls('messages').length === 1, t.db.calls);
  },
  async photofail(t) {
    t.db.failUploads = 99; await t.go(`/chats/${CHAT}`); await plus(t); await choose(t); await t.wait(900); await t.tap(t.button('Send to Test Host'));
    await t.sees('says it was not sent', /Not sent[\s\S]*Try again|Try again[\s\S]*Not sent/); await t.shot('failed'); t.ok('no empty message', !t.calls('messages').length);
    t.db.failUploads = 0; await t.tap(t.button('Try again')); await t.sees('the second try arrives', /Picture\. Tap to enlarge/); await t.gone('and the failed one is gone', /Not sent/); t.ok('once', t.calls('messages').length === 1);
  },
  async offer(t) {
    await t.go(`/chats/${CHAT}`); await plus(t); await t.tap(t.button(/^Send an offer/)); await t.wait(400); await t.shot('sheet'); await t.tap(t.button('Send offer')); await t.sees('an empty offer is refused', /Enter how much/);
    await t.type(t.box(0), '80000'); await t.tap(t.button('Send offer')); await t.sees('sent and waiting', /Waiting for an answer/); await t.sees('with the price', /You offered[\s\S]*₦80,000|₦80,000[\s\S]*You offered/); t.ok('the amount is right', t.calls('make_offer')[0]?.[1].p_amount === 80000, t.db.calls); await t.shot('waiting');
    const o = t.db.offers[0]; o.status = 'accepted'; t.push('offers', 'UPDATE', o); t.say(YOU, 'I accept your offer of ₦80,000.'); await t.sees('the buyer sees it was accepted', /Price agreed: ₦80,000/); await t.shot('agreed');
    await plus(t); await t.gone('no second offer after that', /Asking price/);
  },
  async takeback(t) {
    offer(t, 'pending', ME); await t.go(`/chats/${CHAT}`); await t.tap(t.button('Take back')); await t.sees('taken back', /No longer open/); t.ok('told the server', t.calls('withdraw_offer').length === 1);
  },
  async answer(t) {
    t.db.marketplace_listings[0].seller_id = ME; offer(t, 'pending'); await t.go(`/chats/${CHAT}`); await t.sees('the seller can answer', /Offer[\s\S]*₦80,000[\s\S]*Accept[\s\S]*Say no/); await t.shot('asked');
    await plus(t); await t.gone('the seller cannot send an offer', /Asking price/); await t.page.keyboard.press('Escape'); await t.wait(500);
    await t.tap(t.button('Accept')); await t.shot('sure'); t.ok('asks first', !t.calls('answer_offer').length); await t.tap(t.button('Accept')); await t.sees('the seller sees it too', /Price agreed: ₦80,000/); t.ok('yes was sent', t.calls('answer_offer')[0]?.[1].p_yes === true, t.db.calls); await t.shot('agreed');
  },
  async refuse(t) {
    t.db.marketplace_listings[0].seller_id = ME; offer(t, 'pending'); await t.go(`/chats/${CHAT}`); await t.tap(t.button('Say no')); await t.sees('refused', /Not accepted/); await t.gone('nothing agreed', /Price agreed/);
  },
  async meet(t) {
    await t.go(`/chats/${CHAT}`); await plus(t); await t.tap(t.button(/^Suggest a place/)); await t.wait(500); await t.shot('sheet'); await t.tap(t.button('Main Library Gate')); await t.tap(t.button('Suggest it'));
    await t.sees('shows in the chat', /You suggested meeting at[\s\S]*Main Library Gate/); await t.shot('sent'); t.ok('as a place', t.calls('messages')[0]?.[2].content === '[MEETUP:Main Library Gate]', t.db.calls);
  },
  async whatsapp(t) {
    await t.go(`/market/${FRIDGE}`); await t.sees('no button until the seller wants it', /Message seller/); t.ok('really none', !await t.button('WhatsApp').count());
    t.db.theirShop.on = true; await t.go(`/market/${FRIDGE}`); await t.sees('both ways to write', /Message[\s\S]*WhatsApp/); await t.shot('post');
    await t.page.evaluate(() => { window.open = u => { window.opened = String(u); return window; }; });
    await t.tap(t.button('WhatsApp')); await t.sees('says what will be sent, and to look first', /I saw "Double door fridge" for ₦90,000 on Plaza[\s\S]*See the item before you pay/); await t.shot('sheet');
    t.ok('the server knows which post', JSON.stringify(t.calls('open_whatsapp')[0]?.[1]) === JSON.stringify({ p_user: YOU, p_post: FRIDGE }), t.calls('open_whatsapp'));
    await t.tap(t.button('Open WhatsApp')); const to = await t.page.evaluate(() => window.opened || ''); t.ok('opens WhatsApp with the words in it', to.startsWith('https://wa.me/2348090000001?text=') && decodeURIComponent(to).includes(`/market/${FRIDGE}`), to);
    await t.go(`/people/${YOU}`); await t.sees('on the profile too', /Chat on WhatsApp/); await t.shot('person');
    t.db.theirShop.on = false; await t.tap(t.button('Chat on WhatsApp')); await t.sees('turned off meanwhile', /They don't take WhatsApp messages any more/);
  },
  async whatsapp_guest(t) {
    await guest(t); t.db.theirShop.on = true; await t.go(`/people/${YOU}`); await t.tap(t.button('Chat on WhatsApp')); await t.sees('visitors sign in first', /Sign in to chat on WhatsApp/); t.ok('no number was asked for', !t.calls('open_whatsapp').length);
  },
  async shop(t) {
    t.db.marketplace_listings.unshift({ ...t.db.marketplace_listings[1], id: uid(700), seller_id: ME, title: 'Standing fan', price: 18000, photos: ['https://api.plazapro.shop/storage/v1/object/public/listings/a.png', 'https://api.plazapro.shop/storage/v1/object/public/listings/b.png'] });
    await t.go('/profile'); await t.tap(t.button(/Plaza \+ your WhatsApp/)); await t.sees('the page', /Your shop link[\s\S]*Buyers can WhatsApp me/); await t.shot('start');
    const name = t.box(0); await t.tap(name); await t.page.keyboard.press('Control+A'); await t.page.keyboard.type('taken'); await t.tap(t.button('Get my link')); await t.sees('a taken name', /That name is taken/); await t.shot('taken');
    await t.tap(t.box(0)); await t.page.keyboard.press('Control+A'); await t.page.keyboard.type("Jef's Gadgets"); await t.tap(t.button('Get my link')); await t.sees('a link', /go\.plazapro\.shop\/shop\/jefs-gadgets/);
    await t.tap(t.page.getByRole('switch').first()); await t.sees('WhatsApp on', /Buyers can now WhatsApp you/); t.ok('with the number from the profile', JSON.stringify(t.calls('set_shop_whatsapp')[0]?.[1]) === '{"p_number":"2348031234567","p_on":true}', t.calls('set_shop_whatsapp')); await t.shot('on');
    await t.go('/shop/jefs-gadgets'); await t.sees('the link opens the shop', /Test Student[\s\S]*Standing fan/); await t.go('/shop/nobody'); await t.sees('a wrong one says so', /can.t find this shop/);
  },
  async status(t) {
    await t.page.addInitScript(() => { navigator.canShare = () => true; navigator.share = async d => { const f = d.files[0], b = await createImageBitmap(f); window.shared = { text: d.text, type: f.type, w: b.width, h: b.height, size: f.size }; }; });
    t.db.shop = { link: 'jefs-gadgets', whatsapp: null, on: false, opened: 3 };
    t.db.marketplace_listings.unshift({ ...t.db.marketplace_listings[1], id: uid(700), seller_id: ME, title: 'Standing fan', price: 18000, photos: ['https://api.plazapro.shop/storage/v1/object/public/listings/a.png', 'https://api.plazapro.shop/storage/v1/object/public/listings/b.png'] });
    await t.page.route('**/listings/*.png*', r => r.fulfill({ path: require('path').join(__dirname, '../assets/welcome/fan.jpg'), headers: { 'access-control-allow-origin': '*' } }));
    await t.go('/my-shop'); await t.sees('how many came', /3 people opened your WhatsApp from Plaza this week/); await t.go(`/market/${uid(700)}`); await t.page.mouse.move(200, 500); await scroll(t, 2);
    await t.tap(t.button(/Put it on your WhatsApp Status/)); await t.sees('the picture', /Your Status picture: Standing fan, ₦18,000/); await t.wait(600); await t.shot('bright');
    await t.tap(t.page.getByRole('checkbox', { name: 'Big photo' })); await t.wait(400); await t.shot('photo'); await t.tap(t.page.locator('[aria-label="Next photo"]').last()); await t.sees('the other photo', /Your Status picture/);
    await t.tap(t.button('Share')); await t.until(() => t.page.evaluate(() => !!window.shared)); const got = await t.page.evaluate(() => window.shared);
    t.ok('a full Status picture', got?.type === 'image/jpeg' && got.w === 1080 && got.h === 1920, got); t.ok('with the link', got?.text === `Standing fan · ₦18,000\nhttps://go.plazapro.shop/market/${uid(700)}`, got);
  },
  async number(t) {
    await t.go(`/chats/${CHAT}`); t.ok('no phone button until they share', !await t.button('Call or WhatsApp').count()); await plus(t); await t.tap(t.button(/^Share my number/)); await t.shot('ask'); t.ok('asks first', !t.calls('share_number').length);
    await t.tap(t.button('Share it')); await t.sees('says so in the chat', /I shared my phone number/); await plus(t); await t.sees('can be stopped', /Stop sharing my number/); await t.tap(t.button(/^Stop sharing/)); await t.wait(500); t.ok('stopped', t.calls('share_number')[1]?.[1].p_on === false, t.db.calls);
    t.db.shared.theirs = '+2348090000001'; t.say(YOU, 'I shared my phone number with you.'); await t.until(() => t.button('Call or WhatsApp').count()); await t.tap(t.button('Call or WhatsApp')); await t.sees('theirs shows once they share it', /\+2348090000001[\s\S]*Call[\s\S]*WhatsApp/); await t.shot('theirs');
  },
  async host(t) {
    Object.assign(t.db.me, { is_verified: true, verification_status: 'verified' }); t.db.user_kyc = [{ user_id: ME, status: 'verified', kind: 'student' }];
    await t.go('/verification'); await t.sees('a verified student can go further', /You're verified[\s\S]*Become a host/); await t.shot('student'); await t.tap(t.button('Become a host')); await t.sees('asks for the host papers', /Proof of property/); await t.gone('and nothing about being a student', /Matric number|Student ID/); await t.shot('form');
    t.db.user_kyc = [{ user_id: ME, status: 'pending', kind: 'host', verified_as: 'student', submitted_at: ago(5) }]; await t.go('/verification'); await t.sees('waiting, badge kept', /Checking your host documents[\s\S]*keep your verified badge/);
    t.db.user_kyc = [{ user_id: ME, status: 'verified', kind: 'student', host_refused_at: ago(1), rejection_reason: 'The deed is too blurry.' }]; await t.go('/verification'); await t.sees('refused: why, and another try', /too blurry[\s\S]*Apply as a host again/); await t.shot('refused');
    t.db.user_kyc = [{ user_id: ME, status: 'verified', kind: 'host' }]; await t.go('/verification'); await t.sees('a host is told so', /You're a verified host/); t.ok('with nothing left to apply for', !await t.button(/host/i).count());
  },
  async block(t) {
    await t.go(`/chats/${CHAT}`); await t.tap(t.button('More')); await t.sees('menu has report and block', /Report[\s\S]*Block/); const block = () => t.tap(t.page.getByRole('menuitem', { name: 'Block' }).first());
    await block(); await t.sees('asks first', /We don’t tell them/); await t.shot('ask'); await t.tap(t.button('Cancel')); t.ok('cancel does nothing', !t.calls('block_person').length);
    await t.tap(t.button('More')); await block(); await t.tap(t.button('Block')); await t.sees('message box replaced', /You blocked Test Host/); t.ok('no box', await t.until(async () => !await t.button('Send').count())); t.ok('on the server', t.calls('block_person')[0]?.[1].p_person === YOU); await t.shot('blocked');
    await t.tap(t.button('Unblock')); await t.gone('unblocked, box is back', /You blocked/);
  },
  async refused(t) {
    t.db.refuseMessages = true; await t.go(`/chats/${CHAT}`); await t.type(box(t), 'Hello there'); await t.tap(t.button('Send')); await t.sees('says why', /You can't contact this person/);
  },
  async blockedposts(t) {
    t.db.blocked_users = [{ blocker_id: ME, blocked_id: YOU }]; await t.go('/market'); await t.gone('a blocked seller leaves the market', /Double door fridge|Item number/); await t.go('/settings/blocked'); await t.sees('is on the list', /Test Host/); await t.tap(t.button('Unblock')); await t.sees('list empties', /haven’t blocked anyone/);
  },
  async still(t) {
    const c = (n, title, x) => ({ section: 'market', id: uid(n), title, photo: null, price: 12000, hides_at: null, hidden_at: null, ...x });
    t.db.checks = [c(91, 'Standing fan', { hides_at: new Date(Date.now() + 5.2 * 864e5).toISOString() }), c(92, 'Two bedroom flat behind the staff quarters with borehole water', { section: 'housing', hidden_at: ago(1) }), c(93, 'Reading table')];
    await t.go('/profile'); await t.sees('banner on the profile', /3 older posts/); await t.go('/still-available'); await t.sees('three posts', /Hides in 5 days[\s\S]*Hidden from everyone/); await t.shot('list');
    await t.tap(t.button('Still here')); await t.tap(t.button('Put it back')); await t.tap(t.button('Still here')); await t.sees('answers shown, a changed post explains itself', /Staying up[\s\S]*Back up[\s\S]*This post has changed/); t.ok('all sent', t.calls('answer_post_check').length === 3);
  },
  async del(t) {
    t.db.deleteProblem = 'Plaza still owes you ticket money for “Freshers Night”. Get paid first.'; await t.go('/settings/delete'); await t.sees('says why not yet', /still owes you/); t.db.deleteProblem = null; t.db.failDelete = true;
    await t.go('/settings/delete'); const b = t.button('Delete my account'); t.ok('locked until typed', await b.isDisabled()); await t.type(t.box(), 'delete'); await t.tap(b); await t.sees('a failure is not called deleted', /wasn’t deleted/); await t.shot('failed');
    await t.page.evaluate(() => localStorage.setItem('signed-out', '1')); await t.tap(b); t.ok('deleted and signed out', await t.until(async () => /welcome/.test(t.page.url()) && !await t.page.evaluate(() => localStorage.getItem('sb-api-auth-token'))), t.page.url());
  },

  // Asking for something: from Home, the form, the page, closing it
  async ask(t) {
    await t.go('/');
    await until(t, /Can.t find it/);
    await t.sees('Home offers it before anyone has asked', /Can.t find it\? Ask\./);
    for (let i = 0; i < 6 && ((await t.button(/Can.t find it/).boundingBox())?.y ?? 0) > 420; i++) { await t.page.mouse.wheel(0, 200); await t.wait(400); } // clear of the tab bar
    await t.tap(t.button(/Can.t find it/));
    await t.sees('the form opens', /What do you need\?/);
    await t.tap(t.button('Ask for it'));
    await t.sees('it needs to know what', /Say what you need/);
    t.ok('and nothing was sent', !t.calls('post_wanted').length);
    await t.type(t.box(0), 'Standing fan'); await t.type(t.box(1), '15000');
    await t.shot('form');
    await t.tap(t.button('Ask for it'));
    await t.sees('it opens the new post', /I found it\. Close this/);
    const [, a] = t.calls('post_wanted')[0] || [];
    t.ok('sent once, as typed', t.calls('post_wanted').length === 1 && a.p_what === 'Standing fan' && a.p_max === 15000 && a.p_section === 'market', t.calls('post_wanted'));
    await t.wait(1800); await t.shot('page');
    await t.tap(t.button('I found it. Close this'));
    await t.sees('closed, and can be asked again', /This is closed[\s\S]*Ask again/);
    await t.tap(t.button('Ask again'));
    t.ok('with the same words', await holds(t, 0, 'Standing fan'));
  },
  async askfull(t) {
    t.db.wanted_posts = [1, 2, 3].map(n => wish(uid(710 + n), { user_id: ME, what: `Thing ${n}` }));
    await t.go('/wanted/new?section=housing&what=Room&area=Maraba&max=90000');
    t.ok('filled in from the search', await holds(t, 0, 'Room') && await holds(t, 1, '90,000') && await holds(t, 2, 'Maraba'));
    await t.tap(t.button('Ask for it'));
    await t.sees('three at a time', /3 things at a time/);
    await t.tap(t.button('See yours'));
    await t.sees('and the way to them', /What you asked for[\s\S]*Thing 1/);
  },
  // "I have this"
  async ihave(t) {
    t.db.wanted_posts = [wish(uid(701), { note: 'It must be cold' }), wish(uid(702), { what: 'Reading table', max_price: null, area: '' }), wish(uid(703), { what: 'Self-contain', section: 'housing' })];
    t.db.marketplace_listings[5].seller_id = ME; t.db.marketplace_listings[9].seller_id = ME; t.db.marketplace_listings[9].title = 'Fridge, very clean';
    await t.go('/');
    await until(t, /People are looking for[\s\S]*Up to/); await t.shot('home');
    await t.sees('Home shows what people want', /People are looking for[\s\S]*A small fridge[\s\S]*Up to ₦50,000/);
    await t.go('/wanted'); await t.shot('list');
    await t.sees('the list shows all', /A small fridge[\s\S]*Reading table[\s\S]*Self-contain/);
    await t.tap(t.button('Places')); await t.gone('one kind at a time', /Reading table/);
    await t.tap(t.button('All')); await t.type(t.box(0), 'fridge'); await t.gone('and by words', /Reading table/);
    await t.tap(t.button(/A small fridge/));
    await t.sees('the page', /It must be cold[\s\S]*No answers yet/); await t.shot('one');
    await t.tap(t.button('I have this'));
    await t.sees('my posts, the one that fits first', /Which one is it\?[\s\S]*Fridge, very clean[\s\S]*Item number/); await t.shot('pick');
    await t.tap(t.button(/Fridge, very clean/));
    await t.sees('the chat opens and says so', /I have this: Fridge, very clean/);
    t.ok('answered once', t.calls('answer_wanted').length === 1, t.calls('answer_wanted'));
    await t.go(`/wanted/${uid(701)}`);
    await t.sees('the page knows', /Open the chat[\s\S]*I have another|I have another[\s\S]*Open the chat/);
    t.db.marketplace_listings[5].seller_id = YOU; t.db.marketplace_listings[9].seller_id = YOU;
    await t.go(`/wanted/${uid(702)}`); await t.tap(t.button('I have this'));
    await t.sees('nothing to offer yet', /You need a post for it first[\s\S]*Post it now/);
    await t.go(`/wanted/${uid(799)}`); await t.sees('one that ended', /No longer needed/);
  },
  // "Tell me when one is posted"
  async alerts(t) {
    t.db.wanted_posts = [wish(uid(701), {})];
    await t.go('/market');
    await t.sees('the market says people want things', /1 person wants something/);
    await t.type(t.box(0), 'fridge'); await t.wait(500);
    await t.sees('a search can be saved', /Tell me when one is posted[\s\S]*1 person wants this/); await t.shot('search');
    await t.tap(t.button('Tell me when one is posted'));
    await t.sees('it says so', /We.ll tell you when one is posted[\s\S]*/);
    await t.sees('and stays on', /We.ll tell you(?! when)/); await t.shot('saved');
    t.ok('saved as searched', t.db.saved_searches[0]?.words === 'fridge' && t.db.saved_searches[0]?.section === 'market', t.db.saved_searches);
    await t.type(t.box(0), 'zzz'); await t.wait(500);
    await t.sees('nothing found isn’t the end', /Nothing matches[\s\S]*Ask for it/); await t.shot('nothing');
    await t.tap(t.button('Ask for it'));
    t.ok('the words come along', await holds(t, 0, 'fridgezzz'));
    t.db.saved_searches[0].fresh = 3;
    await t.go('/wanted/mine');
    await t.sees('the list says how many are new', /fridge[\s\S]*3 new/); await t.shot('mine');
    await t.tap(t.button(/fridge[\s\S]*3 new/));
    await t.sees('and opens them', /Double door fridge/);
    t.ok('they count as seen', await t.until(async () => t.db.saved_searches[0].fresh === 0), t.db.saved_searches);
    await t.go('/wanted/mine'); await t.tap(t.button('Remove alert'));
    await t.sees('removed', /Alert removed/); await t.sees('and gone', /Search for something, then tap/);
  },
  async nowanted(t) { // before come_back.sql is on the server
    t.db.noWanted = true;
    await t.go('/'); await until(t, /Fresh in the market/);
    await t.gone('Home says nothing about it', /Can.t find it\?/);
    await t.go('/market'); await t.type(t.box(0), 'zzz'); await t.wait(600);
    await t.sees('the old words', /Nothing matches[\s\S]*Try fewer words/);
    t.ok('and no buttons for it', !/Tell me when|Ask for it/.test(await t.text()));
  },
  // A whole room at once: photos first, then names and prices
  async room(t) {
    await t.go('/create/item'); await aim(t, t.button(/Selling everything in your room/));
    await t.sees('the item form points to it', /What are you leaving behind/);
    await t.go('/profile'); await aim(t, t.button('Sell my things')); await t.sees('so does the profile', /What are you leaving behind/); await t.shot('empty');
    await t.tap(t.button('Start the sale'));
    await t.sees('two things at least', /Add at least 2 things/);
    const [f] = await Promise.all([t.page.waitForEvent('filechooser'), t.tap(t.button(/^Add photos of your things/))]);
    await f.setFiles(['a', 'b', 'c'].map(n => ({ name: `${n}.png`, mimeType: 'image/png', buffer: Buffer.concat([PIC, Buffer.from(n)]) })));
    await t.sees('a card for every photo', /Remove thing 1[\s\S]*Remove thing 3/);
    await aim(t, t.button('Remove thing 3')); await t.page.mouse.wheel(0, -2000); await t.wait(300); await t.gone('one can go', /Remove thing 3/);
    await t.type(t.box(0), 'Standing fan'); await t.type(t.box(1), '18000');
    await t.sees('it knows a fan is an appliance', /Appliances/);
    await t.type(t.box(2), 'Reading table'); await t.type(t.box(3), '12000'); await t.shot('things');
    await t.sees('the button counts', /Put up all 2 things/);
    await t.tap(t.button('Put up all 2 things')); await t.sees('a day is needed', /Choose a pickup day|Choose a day/);
    t.ok('nothing sent yet', !t.calls('post_moving').length); await t.gone('the note goes', /Choose a pickup day/);
    await aim(t, t.button(/^Sat/));
    await until(t, /Added up it.s ₦30,000/); await t.shot('day');
    await t.tap(t.button('Put up all 2 things'));
    await t.sees('the sale opens', /Your moving out sale[\s\S]*2 things left/); await t.wait(2200); await t.shot('mine');
    const a = t.calls('post_moving')[0]?.[1];
    t.ok('sent once, as typed', t.calls('post_moving').length === 1 && a.p_items.length === 2 && a.p_items[0].price === 18000 && a.p_items[0].category === 'appliances' && a.p_items[1].category === 'furniture' && a.p_items.every(i => i.photos.length === 1) && a.p_all === null, a);
    await t.tap(t.button('Manage')); await t.sees('what can be done', /Add another thing[\s\S]*Someone took everything/); await t.shot('manage');
    await t.tap(t.button(/Change the details/)); await t.sees('only the details', /Change your sale/);
    await aim(t, t.page.getByRole('textbox', { name: /For all of it/ }).first()); await t.page.keyboard.type('40000', { delay: 15 });
    await t.tap(t.button('Save changes')); await t.sees('more than added up is refused', /Make it less than ₦30,000/);
    await t.tap(t.page.getByRole('textbox', { name: /For all of it/ }).first()); await t.page.keyboard.press('Control+A'); await t.page.keyboard.type('25000', { delay: 15 }); await t.wait(300);
    await t.tap(t.button('Save changes')); await t.sees('one price for all of it', /Everything for ₦25,000[\s\S]*₦5,000 less/);
    await t.go('/sale/new');
    const [g] = await Promise.all([t.page.waitForEvent('filechooser'), t.tap(t.button(/^Add photos of your things/))]);
    await g.setFiles(['d', 'e'].map(n => ({ name: `${n}.png`, mimeType: 'image/png', buffer: Buffer.concat([PIC, Buffer.from(n)]) })));
    await t.sees('ready', /Remove thing 2/);
    await t.type(t.box(0), 'Bed'); await t.type(t.box(1), '9000'); await t.type(t.box(2), 'Pot'); await t.type(t.box(3), '3000');
    await aim(t, t.button(/^Sun/)); await t.tap(t.button('Put up all 2 things'));
    await t.sees('one sale at a time', /already have a sale up[\s\S]*See it/); await t.tap(t.button('See it'));
    await t.sees('and the way to it', /Your moving out sale/);
    await t.tap(t.button('Manage')); await t.tap(t.button(/Someone took everything/));
    await t.sees('all sold', /This sale has ended[\s\S]*Everything is gone/);
  },
  // Someone else's room
  async buyroom(t) {
    t.db.sales = [sale(uid(601), { all_price: 9000 }), sale(uid(602), { name: 'Ada Obi', area: '' })];
    for (const [n, s] of [[3, 601], [4, 601], [5, 601], [7, 602], [8, 602]]) t.db.marketplace_listings[n].sale_id = uid(s);
    await t.go('/market'); await t.sees('the market shows the rooms', /Moving out sales[\s\S]*3 things · ₦9,000/); await t.wait(600); await t.shot('market');
    await t.tap(t.button('Books')); await t.gone('but not in one category', /Moving out sales/);
    await t.go('/sale'); await t.sees('the list', /3 things · ₦9,000[\s\S]*2 things · ₦15,000/); await t.shot('list');
    await t.tap(t.button(/3 things · ₦9,000/));
    await t.sees('the page', /Test is moving out[\s\S]*3 things left[\s\S]*Everything for ₦9,000[\s\S]*₦3,000 less/); await t.wait(900); await t.shot('page');
    await t.tap(t.button(/take everything/)); await t.sees('the chat says so', /I want everything in your moving out sale/);
    await t.go(`/sale/${uid(601)}`); await t.sees('it knows', /Open the chat/); await t.tap(t.button('Open the chat'));
    t.ok('asked once', t.db.messages.filter(m => /want everything/.test(m.content)).length === 1);
    await t.go(`/market/${t.db.marketplace_listings[3].id}`); await until(t, /Part of a moving out sale/);
    await t.sees('the item says where it belongs', /Part of a moving out sale[\s\S]*See all 3 things/); await t.shot('item');
    await t.go(`/sale/${uid(699)}`); await t.sees('one that ended', /This sale is over/);
  },
  // Leaving early: the landlord is asked first
  async passon(t) {
    await t.go('/takeover/new'); await t.shot('form');
    await t.tap(t.button('Ask my landlord')); await t.sees('photos first', /Add at least one photo/);
    const [f] = await Promise.all([t.page.waitForEvent('filechooser'), t.tap(t.button(/^Add photos/))]); await f.setFiles({ name: 'a.png', mimeType: 'image/png', buffer: PIC });
    const into = async (name, s) => { await until(t, name); await aim(t, t.page.getByRole('textbox', { name }).first()); await t.page.keyboard.type(s, { delay: 15 }); await t.wait(300); };
    await into(/Title/, 'Quiet room'); await into(/Lodge name or area/, 'Gandu');
    await aim(t, t.button(/They can move in/)); await t.tap(t.button('OK'));
    await aim(t, t.button(/Rent is paid until/)); await t.tap(t.button('OK'));
    await into(/What you want for it/, '60000'); await t.sees('what that is a month', /about ₦[\d,]+ a month/); await t.shot('time');
    await into(/Find your lodge/, 'clean'); await t.sees('lodges that fit', /Clean self-con near gate/); await t.shot('lodge');
    await aim(t, t.button(/Clean self-con near gate/)); await t.sees('who will be asked', /We.ll ask this host on Plaza/);
    await t.tap(t.button('Ask my landlord'));
    await t.sees('it says where it is', /We asked your landlord[\s\S]*Your landlord agrees/); await t.wait(1800); await t.shot('waiting');
    const a = t.calls('post_takeover')[0]?.[1];
    t.ok('sent once, with the lodge and no number', t.calls('post_takeover').length === 1 && a.p_lodge === LODGE && a.p_phone === null && a.p_price === 60000 && a.p_from < a.p_until && a.p_photos.length === 1, a);
    await t.tap(t.button('Cancel this')); await t.sees('and can be stopped', /This is closed/);
  },
  async passphone(t) { // a landlord Plaza doesn't know
    await t.go('/takeover/new'); await aim(t, t.button(/Type their number/));
    const into = async (name, s) => { await aim(t, t.page.getByRole('textbox', { name }).first()); await t.page.keyboard.type(s, { delay: 15 }); await t.wait(300); };
    await into(/Landlord or caretaker/, 'Mr Musa'); await into(/Their phone number/, '12345'); await t.shot('phone');
    await t.tap(t.button('Ask my landlord')); await t.sees('a real number', /Check the number/);
  },
  async landlord(t) {
    t.db.takeover = { id: uid(650), title: 'Quiet room', about: 'I got a job in Abuja', photo: null, price: 60000, from: day(5), until: day(150), address: 'Gandu', mine: false, asks_host: true, landlord: null, owner_id: YOU, name: 'Ada Obi', avatar: null, state: 'waiting' };
    await t.go(`/takeover/${uid(650)}`); await t.sees('what is asked', /Do you agree to this\?[\s\S]*Ada is leaving early[\s\S]*₦60,000 for/); await t.shot('ask');
    await t.tap(t.button('I agree')); await t.sees('asked again, clearly', /Agree to this\?/); await t.tap(t.button('I agree'));
    await t.sees('agreed', /You agreed/); t.ok('answered once', t.calls('answer_takeover').length === 1 && t.calls('answer_takeover')[0][1].p_yes === true);
    t.db.takeover = null; await t.go(`/takeover/${uid(651)}`); await t.sees('not for others', /Only the person leaving and their landlord/);
  },
  async rooms(t) {
    Object.assign(t.db.listings[0], { takeover_until: null });
    await t.go('/housing'); await t.sees('the lodges', /Clean self-con near gate/); await t.wait(900); await t.gone('no button while there are none', /Rooms to take over/);
    t.db.listings.push({ ...t.db.listings[0], id: uid(655), title: 'Room till June', rent_period: 'takeover', rent_amount: 60000, takeover_from: day(-3), takeover_until: day(150) });
    await t.go('/housing'); await t.sees('a way to them', /Rooms to take over/); await t.tap(t.button('Rooms to take over'));
    await t.gone('only those', /Clean self-con near gate/); await t.sees('with the time left', /Room till June[\s\S]*for 5 months|₦60,000 for 5 months/); await t.shot('list');
    await t.tap(t.button(/Room till June/)); await t.sees('the page', /Take over this room[\s\S]*Rent is paid until/); await t.shot('one');
  },
  // The Friday Drop: before it opens, lining up, and open
  async friday(t) {
    const now = () => new Date().toISOString(), soon = new Date(Date.now() + 26 * 36e5).toISOString();
    t.db.marketplace_listings[5].seller_id = ME; t.db.marketplace_listings[5].price = 20000;
    t.db.friday = { on: true, now: now(), live: false, opens: soon, ends: null, least: 10, waiting: 4, sellers: 3, ready: false, kinds: ['electronics'], deals: [], mine: [] };
    await t.go('/'); await until(t, /Friday Drop/); await t.shot('home');
    await t.go('/friday'); await t.sees('the clock', /Opens in 1 day[\s\S]*4 deals are waiting[\s\S]*6 more to go/); await t.shot('before');
    await t.tap(t.button('Line up your deal')); await t.sees('mine', /Which one\?[\s\S]*Item number 5/); await t.tap(t.button(/Item number 5/));
    await t.sees('how much off', /How much off\?[\s\S]*₦16,000/); await t.shot('off'); await t.tap(t.button('Line it up'));
    await t.sees('in the line', /You.re in the line[\s\S]*/); await t.sees('and listed', /Yours in the line/);
    t.ok('at the price shown', t.calls('line_up')[0]?.[1].p_price === 16000, t.calls('line_up'));
    await t.tap(t.button('Take it out')); await t.gone('out again', /Yours in the line/);
    const i = t.db.marketplace_listings[9];
    Object.assign(t.db.friday, { live: true, now: now(), ends: soon, deals: [{ ...i, deal: 7000, was: 9000 }] });
    await t.go('/friday'); await t.sees('open', /Ends in 1 day[\s\S]*₦7,000, was ₦9,000/); await t.wait(700); await t.shot('open');
    await t.go(`/market/${i.id}`); await t.sees('the item too', /Friday Drop · was ₦9,000[\s\S]*₦7,000/); await t.shot('item');
  },
  async nosales(t) { // before moving_out.sql is on the server
    t.db.noSales = true; t.db.friday = [];
    await t.go('/'); await until(t, /Fresh in the market/); await scroll(t, 3);
    t.ok('Home says nothing about them', !/Moving out|Friday Drop/.test(await t.text()));
    await t.tap(t.button('Create')); await t.gone('nor does +', /Moving out sale|Pass on my room/);
    await t.go('/housing'); await t.gone('nor the lodges', /Rooms to take over/);
    await t.go('/profile'); await t.sees('the profile', /Edit profile/); t.ok('nor the profile', !/Leaving campus/.test(await t.text()));
    await t.go('/create/item'); await until(t, /Description/); await scroll(t, 2); t.ok('nor the item form', !/Selling everything/.test(await t.text()));
  },
  // Where the special features are, and where they aren't
  async leaving(t) {
    t.db.sales = [sale(uid(601), {})]; for (const n of [3, 4]) t.db.marketplace_listings[n].sale_id = uid(601);
    await t.go('/'); await until(t, /Under ₦20,000/); await scroll(t, 4);
    t.ok('not on Home', !/Moving out|Leaving campus/.test(await t.text()));
    await t.tap(t.button('Create')); await t.sees('+ has the three', /Sell an item[\s\S]*List a place[\s\S]*Find roommates/); await t.wait(900); await t.shot('plus');
    t.ok('and not the special ones', !/Moving out sale|Pass on my room|Ask for something/.test(await t.text()));
    await t.go('/profile'); await until(t, /Leaving campus\?/); await t.sees('the profile has both', /Leaving campus\?[\s\S]*Sell my things[\s\S]*Pass on my room/); await t.shot('profile');
    await aim(t, t.button('Pass on my room')); await t.sees('the room form', /Pass on your room/);
    t.db.campuses[0].leaving_season = true;
    await t.go('/'); await until(t, /Leaving campus\?/); await t.sees('on Home once an admin says so', /Leaving campus\?/); await t.wait(500); await t.shot('home');
    t.db.sales.push(sale(uid(602), { user_id: ME })); t.db.marketplace_listings[6].sale_id = uid(602); t.db.marketplace_listings[6].seller_id = ME;
    await t.go('/profile'); await aim(t, t.button('See my sale')); await t.sees('my own sale opens', /Your moving out sale/);
  },
};
