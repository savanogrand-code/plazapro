import { render } from 'preact';
import { useEffect, useRef, useState } from 'preact/hooks';
import { auth, fn, forget, refresh, rpc, say, useLoad, whenLocked, type Row } from './api';
import { Desk } from './desk';
import { Controls, Home, Log, Messages, Money, People, PersonPage, PostPage, Posts, Team, TwoStep } from './pages';
import { Field, Icon, Person, Sheet, Toasts, kinds, naira, toast } from './ui';
import logo from './logo.webp';
import './style.css';

const nav: [string, string, boolean][] = [['queue', 'Queue', false], ['home', 'Home', false], ['people', 'People', false], ['posts', 'Posts', false], ['money', 'Money', true], ['messages', 'Messages', true], ['controls', 'Controls', true], ['team', 'Team', true], ['log', 'Log', true]];
const IDLE = 30 * 60e3;
const Logo = ({ s }: { s: number }) => <img src={logo} width={s} height={s} alt="" />;

function useHash() {
  const [h, set] = useState(location.hash);
  useEffect(() => { const f = () => { set(location.hash); scrollTo(0, 0); }; addEventListener('hashchange', f); return () => removeEventListener('hashchange', f); }, []);
  const [path, query] = h.replace(/^#\/?/, '').split('?');
  return { parts: path.split('/').map(decodeURIComponent), query: new URLSearchParams(query) };
}

function SignIn({ start, ok }: { start: 'in' | 'code'; ok: () => void }) {
  const [step, setStep] = useState<'in' | 'mail' | 'code'>(start), [email, setEmail] = useState(''), [pass, setPass] = useState(''), [code, setCode] = useState(''), [busy, setBusy] = useState(false), [error, setError] = useState('');
  const go = (f: () => Promise<string | void>) => async (e?: Event) => { e?.preventDefault(); if (busy) return; setBusy(true); setError(''); try { const m = await f(); if (m) setError(m); } catch (x) { setError(say(x)); } setBusy(false); };
  const password = go(async () => { const { error: e } = await auth.signInWithPassword({ email: email.trim(), password: pass }); if (e) return /network|fetch/i.test(e.message) ? 'No connection. Check your internet and try again.' : 'That email and password don’t match.'; setPass(''); ok(); });
  const send = go(async () => { if (!/.+@.+\..+/.test(email)) return 'Type your email first.'; await fn('admin-auth-otp', { email: email.trim() }); setCode(''); setStep('mail'); });
  const mail = go(async () => { const { error: e } = await auth.verifyOtp({ email: email.trim(), token: code.trim(), type: 'magiclink' }).then(async (r) => r.error ? auth.verifyOtp({ email: email.trim(), token: code.trim(), type: 'email' }) : r); if (e) return 'That code is wrong or too old.'; ok(); });
  const second = go(async () => { const l = await auth.mfa.listFactors(), f = l.data?.totp[0]; if (!f) return 'Sign out and try again.'; const { error: e } = await auth.mfa.challengeAndVerify({ factorId: f.id, code: code.trim() }); if (e) { setCode(''); return 'That code didn’t work. Wait for a new one and try again.'; } ok(); });
  return <main class="door"><div class="card pad"><Logo s={52} />
    {step === 'in' && <form onSubmit={password}><h1>Plaza Admin</h1><Field label="Email" type="email" value={email} set={setEmail} autocomplete="username" required /><Field label="Password" type="password" value={pass} set={setPass} autocomplete="current-password" required />{error && <p class="error" role="alert">{error}</p>}<button class="btn big dark" disabled={busy}>{busy ? 'One moment…' : 'Sign in'}</button><button type="button" class="btn big" disabled={busy} onClick={() => send()}>Email me a code instead</button></form>}
    {step === 'mail' && <form onSubmit={mail}><h1>Check your email</h1><p>If {email} is on the team, a 6-number code is on its way.</p><Field label="Code" value={code} set={setCode} inputMode="numeric" autocomplete="one-time-code" maxLength={8} autofocus />{error && <p class="error" role="alert">{error}</p>}<button class="btn big dark" disabled={busy || code.trim().length < 6}>Sign in</button><button type="button" class="btn big" onClick={() => { setError(''); setStep('in'); }}>Back</button></form>}
    {step === 'code' && <form onSubmit={second}><h1>One more step</h1><p>Type the code from your authenticator app.</p><Field label="Code" value={code} set={setCode} inputMode="numeric" autocomplete="one-time-code" maxLength={6} autofocus />{error && <p class="error" role="alert">{error}</p>}<button class="btn big dark" disabled={busy || code.trim().length !== 6}>Continue</button><button type="button" class="btn big" onClick={leave}>Sign out</button></form>}
  </div></main>;
}
const leave = async () => { forget(); await auth.signOut({ scope: 'local' }).catch(() => {}); location.hash = ''; location.reload(); };

function Search({ close }: { close: () => void }) {
  const [t, setT] = useState(''), [q, setQ] = useState('');
  useEffect(() => { const x = setTimeout(() => setQ(t.trim()), 250); return () => clearTimeout(x); }, [t]);
  const r = useLoad(q.length > 1 ? 'console_find' : null, { p_q: q }), d = r.data, none = d && !d.people.length && !d.posts.length && !d.payments.length;
  return <Sheet title="Find anything" close={close}><label class="find"><Icon n="find" /><input type="search" autofocus value={t} aria-label="Search" placeholder="A person, a post or a payment" onInput={(e) => setT(e.currentTarget.value)} onKeyDown={(e) => { if (e.key === 'Enter') e.currentTarget.closest('.inside')?.querySelector<HTMLElement>('.found a')?.click(); }} /></label>
    <div class="found" onClick={(e) => { if ((e.target as HTMLElement).closest('a')) close(); }}>{r.error && <p class="error">{r.error}</p>}{d?.people.map((p: Row) => <Person p={p} sub={p.email ?? (p.suspended ? 'Suspended' : '')} />)}{d?.posts.map((p: Row) => <a class="row who" href={`#/posts/${p.kind}/${p.id}`}><span class="dot" style={{ background: kinds[p.kind].color }} /><span class="grow"><b>{p.title}</b><small>{kinds[p.kind].one}, {p.owner ?? 'no owner'}</small></span></a>)}{d?.payments.map((p: Row) => <a class="row who" href={`#/people/${p.user_id}`}><span class="dot" /><span class="grow"><b>{naira(p.amount)}</b><small>{p.reference}, {p.name}</small></span></a>)}{none && <p class="muted">Nothing matches.</p>}</div></Sheet>;
}

function Inside({ me }: { me: Row }) {
  const { parts, query } = useHash(), [campus, setCampus] = useState<string | null>(() => { const c = localStorage.getItem('plaza-admin-campus'); return me.campuses.some((x: Row) => x.id === c) ? c : null; }), [find, setFind] = useState(false), [menu, setMenu] = useState(false);
  const page = parts[0] || 'queue', admin = me.role !== 'moderator', mine = nav.filter((n) => admin || !n[2]), w = useLoad('console_waiting', { p_campus: campus }).data;
  const n = w ? w.report + w.id + w.post + w.paper + w.payout : 0, at = { campus, me, query };
  useEffect(() => { document.title = `${n ? `(${n}) ` : ''}Plaza Admin`; }, [n]);
  useEffect(() => { setMenu(false); }, [page]);
  useEffect(() => {
    const k = (e: KeyboardEvent) => { if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); setFind(true); } };
    const back = () => { if (!document.hidden) refresh('console_waiting'); };
    const t = setInterval(() => { if (!document.hidden) { refresh('console_waiting'); if ((location.hash.replace(/^#\/?/, '') || 'queue') === 'home') refresh('console_home'); } }, 60e3);
    addEventListener('keydown', k); document.addEventListener('visibilitychange', back);
    return () => { removeEventListener('keydown', k); document.removeEventListener('visibilitychange', back); clearInterval(t); };
  }, []);
  const seen = useRef(n);
  useEffect(() => { if (n > seen.current) refresh('console_desk'); seen.current = n; }, [n]);
  const allowed = mine.some((x) => x[0] === page);
  const link = ([k, t]: [string, string, boolean]) => <a href={`#/${k}`} class={page === k ? 'on' : ''} aria-current={page === k ? 'page' : undefined}><Icon n={k} s={21} /><span>{t}</span>{k === 'queue' && n > 0 && <em>{n > 99 ? '99+' : n}</em>}</a>;
  return <><nav class="side" aria-label="Pages"><a class="brand" href="#/queue"><Logo s={38} />Plaza</a>{mine.map(link)}<span class="grow" /><button class="asbtn" onClick={leave}><Icon n="out" s={21} /><span>Sign out</span></button></nav>
    <div class="body"><header><Logo s={34} /><label class="sel"><span class="hid">Campus</span><select value={campus ?? ''} onChange={(e) => { const c = e.currentTarget.value || null; setCampus(c); if (c) localStorage.setItem('plaza-admin-campus', c); else localStorage.removeItem('plaza-admin-campus'); }}><option value="">All campuses</option>{me.campuses.map((c: Row) => <option value={c.id}>{c.short}{c.open ? '' : ' (closed)'}</option>)}</select></label><button class="seek" onClick={() => setFind(true)}><Icon n="find" /><span>Find anyone or anything</span><kbd>Ctrl K</kbd></button></header>
      <main>{!allowed ? <div class="card pad mid"><p>This page isn’t here, or only admins can open it.</p><a class="btn" href="#/queue">Go to the queue</a></div> : page === 'queue' ? <Desk key={campus ?? ''} campus={campus} me={me} /> : page === 'home' ? <Home {...at} /> : page === 'people' ? parts[1] ? <PersonPage key={parts[1]} {...at} id={parts[1]} /> : <People {...at} /> : page === 'posts' ? parts[2] ? <PostPage key={parts[2]} {...at} kind={parts[1]} id={parts[2]} /> : <Posts {...at} /> : page === 'money' ? <Money {...at} /> : page === 'messages' ? <Messages {...at} /> : page === 'controls' ? <Controls {...at} /> : page === 'team' ? <Team {...at} /> : <Log {...at} />}</main></div>
    <nav class="tabs" aria-label="Pages">{mine.slice(0, 4).map(link)}<button class={`asbtn ${mine.slice(4).some((x) => x[0] === page) ? 'on' : ''}`} onClick={() => setMenu(true)}><Icon n="more" s={21} /><span>More</span></button></nav>
    {menu && <Sheet title="More" close={() => setMenu(false)}><div class="menu" onClick={(e) => { if ((e.target as HTMLElement).closest('a')) setMenu(false); }}>{mine.slice(4).map(link)}<button class="asbtn" onClick={leave}><Icon n="out" s={21} /><span>Sign out</span></button></div></Sheet>}{find && <Search close={() => setFind(false)} />}</>;
}

function App() {
  const [s, set] = useState<{ at: 'wait' | 'door' | 'code' | 'setup' | 'in' | 'down'; me?: Row }>({ at: 'wait' });
  const load = async () => {
    const { data } = await auth.getSession();
    if (!data.session) return set({ at: 'door' });
    try {
      const me = await rpc<Row | null>('console_me');
      if (!me) { await auth.signOut({ scope: 'local' }); toast('This account isn’t on the Plaza team.', true); return set({ at: 'door' }); }
      localStorage.setItem('plaza-admin-seen', String(Date.now()));
      set({ at: me.ok ? 'in' : me.enrolled ? 'code' : 'setup', me });
    } catch { set({ at: 'down' }); }
  };
  useEffect(() => {
    // Half an hour without a touch signs you out, also after closing the page
    const last = Number(localStorage.getItem('plaza-admin-seen') ?? 0);
    if (last && Date.now() - last > IDLE) auth.signOut({ scope: 'local' }).catch(() => {}).then(load); else load();
    whenLocked(load);
    let t = 0;
    const touch = () => { if (Date.now() - t > 15e3) { t = Date.now(); const was = Number(localStorage.getItem('plaza-admin-seen') ?? t); if (t - was > IDLE) return leave(); localStorage.setItem('plaza-admin-seen', String(t)); } };
    const tick = setInterval(async () => { if (Date.now() - Number(localStorage.getItem('plaza-admin-seen') ?? Date.now()) > IDLE && (await auth.getSession()).data.session) leave(); }, 30e3);
    ['pointerdown', 'keydown', 'wheel', 'touchmove'].forEach((e) => addEventListener(e, touch, { passive: true }));
    return () => clearInterval(tick);
  }, []);
  return <>{s.at === 'wait' ? <main class="door"><Logo s={64} /></main> : s.at === 'down' ? <main class="door"><div class="card pad mid"><p>Plaza’s server didn’t answer. Check your internet and try again.</p><button class="btn dark" onClick={load}>Try again</button></div></main> : s.at === 'door' ? <SignIn key="in" start="in" ok={load} /> : s.at === 'code' ? <SignIn key="code" start="code" ok={load} /> : s.at === 'setup' ? <main class="door"><div class="card pad"><Logo s={52} /><TwoStep me={s.me!} forced done={load} /><button class="btn big" onClick={leave}>Sign out</button></div></main> : <Inside me={s.me!} />}<Toasts /></>;
}
if ('serviceWorker' in navigator) navigator.serviceWorker.getRegistrations().then((r) => r.forEach((x) => x.unregister())).catch(() => {}); // left by the old admin
render(<App />, document.getElementById('app')!);
