// Fills the landing page with real posts. Without a connection the page still works: it keeps its own pictures.
(() => {
  const APP = 'https://app.plazapro.shop', API = 'https://api.plazapro.shop/rest/v1/';
  const key = document.querySelector('meta[name=plaza-key]')?.content || '';
  const $ = (s, el = document) => el.querySelector(s), $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const calm = matchMedia('(prefers-reduced-motion:reduce)').matches;
  const naira = n => '₦' + Number(n).toLocaleString('en-NG');

  let near = true;
  async function ask(path, direct) {
    if (!/^[\w.-]{20,}$/.test(key)) throw 0;
    // Our own address passes this on to the server, without a second connection. If it can't, ask the server itself.
    for (const at of near && !direct ? ['/feed/', API] : [API]) {
      try {
        const r = await fetch(at + path, { headers: { apikey: key, Prefer: 'count=exact' }, signal: AbortSignal.timeout?.(10000) });
        const total = +((r.headers.get('content-range') || '').split('/')[1] ?? NaN);
        if (r.ok && total >= 0) return { rows: await r.json(), total };
      } catch {}
      if (!direct) near = false;
    }
    throw 0;
  }
  const kinds = {
    market: { table: 'marketplace_listings?select=id,title,price,category,photos,place:location_text', at: '/market/', price: p => naira(p.price) },
    housing: { table: 'listings?select=id,title,price:rent_amount,rent_period,category,photos,place:address', at: '/housing/', price: p => naira(p.price) + (p.rent_period === 'yearly' ? ' a year' : '') },
  };
  const load = (kind, more) => dress(kind, ask(kinds[kind].table + '&status=eq.active' + more));
  const dress = (kind, got) => got.then(({ rows, total }) => ({ total, rows: rows.map(p => ({ ...p, kind, pic: small(p.photos?.[0]) })) }));
  // Only our own pictures, in the size the app uses for its cards, so a copy is usually waiting close by.
  const small = u => typeof u !== 'string' || u.includes('?') ? null
    : u.startsWith('https://res.cloudinary.com/drjomxmbv/image/upload/') ? u.replace('/upload/', '/upload/f_auto,q_auto:eco,c_limit,w_480/')
    : /^https:\/\/api\.plazapro\.shop\/storage\/v1\/object\/public\/.+\.(jpe?g|png|webp|heic|gif)$/i.test(u) ? u.replace('/object/', '/render/image/') + '?width=480&quality=70&resize=contain' : null;

  const el = (tag, cls, text) => { const e = document.createElement(tag); if (cls) e.className = cls; if (text != null) e.textContent = text; return e; };
  function tile(p, a = el('a', 'tile')) {
    a.href = APP + kinds[p.kind].at + encodeURIComponent(p.id);
    const img = new Image(440, 440), tag = el('span', 'tag');
    img.alt = ''; img.src = p.pic;
    tag.append(el('b', '', kinds[p.kind].price(p)), el('span', '', p.title));
    a.replaceChildren(img, tag);
    return a;
  }
  const ready = p => new Promise(ok => { const i = new Image(); i.onload = () => ok(true); i.onerror = () => ok(false); i.src = p.pic; });

  // ── Sections ──
  const tabs = $$('[role=tab]'), board = $('.board');
  function open(tab, focus) {
    for (const t of tabs) {
      const on = t === tab;
      t.setAttribute('aria-selected', on); t.tabIndex = on ? 0 : -1;
      $('#' + t.getAttribute('aria-controls')).hidden = !on;
    }
    board.style.setProperty('--tone', tab.dataset.tone);
    if (focus) tab.focus({ preventScroll: true });
    const bar = tab.parentElement;
    bar.scrollTo({ left: tab.offsetLeft - bar.offsetLeft - (bar.clientWidth - tab.offsetWidth) / 2, behavior: calm ? 'auto' : 'smooth' });
  }
  tabs.forEach((t, i) => {
    t.onclick = () => open(t);
    t.onkeydown = e => {
      const to = { ArrowRight: i + 1, ArrowLeft: i - 1, Home: 0, End: tabs.length - 1 }[e.key];
      if (to != null) { e.preventDefault(); open(tabs.at(to % tabs.length), true); }
    };
  });

  // The page says "soon" until the team has opened that part in the admin panel.
  if (board) ask('rpc/my_sections?p_campus=fulafia', true).then(({ rows }) => {
    for (const r of rows) if (r.status === 'on') for (const id of ['t-', 'p-']) $('#' + id + r.section)?.removeAttribute('data-soon');
  }).catch(() => {});

  // ── Search ──
  const input = $('#q'), box = $('.found'), say = $('#say');
  if (input) {
    let turn = 0, wait;
    const close = () => { turn++; box.hidden = true; input.setAttribute('aria-expanded', 'false'); };
    const show = (...nodes) => { box.replaceChildren(...nodes); box.hidden = false; input.setAttribute('aria-expanded', 'true'); };
    async function search() {
      const words = input.value.replace(/[^\p{L}\p{N} ]/gu, ' ').trim().split(/\s+/).filter(Boolean).slice(0, 5);
      if (words.join('').length < 2) return close();
      let done = false;
      const mine = ++turn, like = words.map(w => '&title=ilike.' + encodeURIComponent('*' + w + '*')).join('');
      setTimeout(() => { if (mine === turn && !done) show(el('p', '', 'Looking…')); }, 400);
      try {
        // The app's own search knows misspellings and other names (fridge, refrigerator), one campus at a time.
        // When it finds nothing or doesn't answer, look for the words in the titles of every campus.
        const smart = (kind, limit) => dress(kind, ask(`rpc/${kind}_search?p_campus=fulafia&p_words=${encodeURIComponent(words.join(' '))}&${kinds[kind].table.split('?')[1]}&status=eq.active&limit=${limit}`, true));
        let found = await Promise.all([smart('housing', 4), smart('market', 8)]).catch(() => null);
        if (mine !== turn) return;
        if (!found?.some(f => f.total)) found = await Promise.all([load('housing', like + '&limit=4'), load('market', like + '&limit=8')]);
        if (mine !== turn) return;
        done = true;
        const named = p => words.every(w => p.title.toLowerCase().includes(w.toLowerCase().replace(/s$/, '')));
        const all = found.flatMap(f => f.rows), rows = [...all.filter(named), ...all.filter(p => !named(p))], n = found[0].total + found[1].total;
        say.textContent = n ? n + (n === 1 ? ' result' : ' results') : 'Nothing found';
        if (!n) return show(el('p', '', 'Nobody has posted that yet. Try a shorter word, or look through everything in the app.'));
        show(...rows.map(p => {
          const a = el('a'), i = p.pic ? Object.assign(new Image(52, 52), { src: p.pic, alt: '' }) : el('i');
          a.href = APP + kinds[p.kind].at + encodeURIComponent(p.id);
          a.append(i, el('span', '', p.title), el('b', '', kinds[p.kind].price(p)));
          return a;
        }));
      } catch { done = true; if (mine === turn) show(el('p', '', "Search isn't answering right now. Open Plaza and look there.")); }
    }
    input.oninput = () => { clearTimeout(wait); wait = setTimeout(search, 250); };
    $('.find form').onsubmit = e => { e.preventDefault(); clearTimeout(wait); input.value.trim() ? search() : location.assign(APP + '/market'); };
    $('.find').onkeydown = e => {
      if (e.key === 'Escape') { close(); input.focus(); }
      const links = $$('a', box), at = links.indexOf(document.activeElement);
      if (!box.hidden && links.length && (e.key === 'ArrowDown' || e.key === 'ArrowUp')) { e.preventDefault(); (e.key === 'ArrowDown' ? links[at + 1] || links[0] : links[at - 1] || input).focus(); }
    };
    document.addEventListener('click', e => { if (!e.target.closest('.find,.quick')) close(); });
    $$('.quick button').forEach(b => b.onclick = () => { input.value = b.textContent; input.focus(); search(); });

    // Types out things people really look for, until someone uses the box.
    if (!calm) {
      const ideas = ['standing fan', 'self contain', 'sneakers', 'laptop', 'hoodie'], first = input.placeholder;
      let i = 0, n = 0;
      const tick = () => {
        if (input.value || document.activeElement === input) { input.placeholder = first; return setTimeout(tick, 2500); }
        const w = ideas[i % ideas.length];
        input.placeholder = 'Try “' + w.slice(0, ++n) + (n >= w.length ? '”' : '');
        if (n >= w.length) { n = 0; i++; }
        setTimeout(tick, n ? 85 : 2200);
      };
      setTimeout(tick, 2500);
    }
  }

  // ── Real posts ──
  const wall = $('.wall');
  if (wall) (async () => {
    const newest = '&order=boosted_at.desc.nullslast,created_at.desc&limit=60';
    const [m, h] = await Promise.all([load('market', newest), load('housing', newest)]).catch(() => []);
    if (!m) return;
    $('.now').textContent = `Right now: ${m.total} things for sale and ${h.total} ${h.total === 1 ? 'place' : 'places'} to stay.`;
    const fill = async (sel, rows) => {
      const good = [];
      for (const p of rows) { if (good.length === 6) break; if (await ready(p)) good.push(p); }
      if (good.length > 1) $(sel).replaceChildren(...good.map(p => tile(p)));
    };
    const items = m.rows.filter(p => p.pic), rooms = h.rows.filter(p => p.pic);
    // One of each kind before a second of any.
    const seen = {}, mixed = items.map((p, i) => ({ p, k: (seen[p.category] = (seen[p.category] || 0) + 1) * 1000 + (p.category === 'fashion' ? 500 : 0) + i })).sort((a, b) => a.k - b.k).map(x => x.p);
    const line = [];
    for (let i = 0; i < 14; i++) { const p = i % 4 === 1 ? rooms[(i - 1) / 4] : mixed.shift(); if (p) line.push(p); }
    const spots = $$('.tile', wall);
    let at = 0, turn = 0;
    const next = async spot => {
      const p = line[at++ % line.length];
      if (!p || !await ready(p)) return;
      spot.classList.add('out');
      setTimeout(() => { tile(p, spot); requestAnimationFrame(() => spot.classList.remove('out')); }, calm ? 0 : 350);
    };
    for (const s of spots) next(s);
    if (!calm && line.length > spots.length) setInterval(() => {
      if (document.hidden || wall.matches(':hover,:focus-within') || scrollY > innerHeight) return;
      next(spots[[0, 3, 1, 2][turn++ % 4]]);
    }, 3600);
    // The rest only when someone gets near it.
    new IntersectionObserver((e, o) => { if (e.some(x => x.isIntersecting)) { o.disconnect(); fill('#row-housing', rooms); fill('#row-market', items); } }, { rootMargin: '400px' }).observe(board);
  })();

  // ── Contact page ──
  const write = $('.write');
  if (write) write.onsubmit = e => {
    e.preventDefault();
    const f = new FormData(write), text = `Hello Plaza, my name is ${f.get('name')}.\n\n${f.get('message')}`;
    location.href = e.submitter?.value === 'mail' ? 'mailto:customer@plazapro.shop?subject=' + encodeURIComponent('Message from ' + f.get('name')) + '&body=' + encodeURIComponent(text) : 'https://wa.me/2348140007529?text=' + encodeURIComponent(text);
  };
})();
