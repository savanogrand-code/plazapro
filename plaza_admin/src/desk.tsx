import { useEffect, useRef, useState } from 'preact/hooks';
import { fn, privateFile, refresh, removeFiles, rpc, say, useLoad, type Row } from './api';
import { Ask, Field, Icon, Person, Pic, Reason, Sheet, Tag, Wait, ago, day, kinds, naira, num, people, reasons, safeLink, toast } from './ui';

const names: Row = { report: 'Report', id: 'ID check', post: 'New post', paper: 'Paper', payout: 'Payout' };
const tint: Row = { report: '#FFB3A7', id: '#FFD84D', post: '#8EC5FF', paper: '#C5D86D', payout: '#7FE0C8' };
const ideas: Row = {
  report: ['This looks like a scam.', 'The photos aren’t of the real thing.', 'This isn’t allowed on Plaza.', 'The details are wrong.'],
  id: ['The photo is too blurry to read.', 'The name doesn’t match your profile.', 'This ID has expired.', 'We need to see the whole card.'],
  post: ['Add a clear photo.', 'The details are missing or wrong.', 'This isn’t allowed on Plaza.'],
  paper: ['The photo is too blurry to read.', 'We already have this paper.', 'Some pages are missing.', 'This isn’t a study paper.'],
};
const question = (j: Row) => {
  const d = j.data;
  return j.type === 'id' ? `Is this ${d.title ?? 'the right person'}?` : j.type === 'report' ? d.kind === 'user' ? `Is ${d.title} a problem?` : `Should “${d.title}” stay up?` : j.type === 'post' ? `Can “${d.title}” go live?` : j.type === 'paper' ? `Is ${d.title} ready for students?` : `Pay ${d.organizer} ${naira(d.owed)}`;
};
const pathIn = (bucket: string, v: string) => decodeURIComponent((v.split(`${bucket}/`).pop() ?? v).split('?')[0]);

/** Private photos, fetched only when shown and dropped from memory after. */
export function PrivatePics({ bucket, files }: { bucket: string; files: [string, string][] }) {
  const [urls, set] = useState<Row>({}), [open, setOpen] = useState<string | null>(null);
  const key = files.map((f) => f[1]).join();
  useEffect(() => {
    let on = true; const made: string[] = [];
    set({});
    files.forEach(async ([n, p]) => { let u = 'bad'; try { u = URL.createObjectURL(await privateFile(bucket, pathIn(bucket, p))); made.push(u); } catch { /* shown as missing */ } if (on) set((x) => ({ ...x, [n]: u })); else if (u !== 'bad') URL.revokeObjectURL(u); });
    return () => { on = false; made.forEach((u) => URL.revokeObjectURL(u)); };
  }, [key]);
  return <div class="ids">{files.map(([n]) => urls[n] === 'bad' ? <div class="idpic mid">{n}<small>This photo can’t be opened.</small></div> : <button class="idpic" onClick={() => urls[n] && setOpen(n)} aria-label={`Open ${n}`}>{urls[n] ? <img src={urls[n]} alt={n} /> : <span class="sk full" />}<small>{n}</small></button>)}
    {open && <Sheet title={open} wide close={() => setOpen(null)}><Zoom src={urls[open]} /></Sheet>}</div>;
}
function Zoom({ src }: { src: string }) { const [big, set] = useState(false); return <div class="zoom"><button class="plain" aria-label={big ? 'Make smaller' : 'Make bigger'} onClick={() => set(!big)}><img src={src} alt="" style={big ? { width: '220%', maxWidth: 'none' } : undefined} /></button></div>; }

function Body({ j }: { j: Row }) {
  const d = j.data;
  if (j.type === 'id') return <div class="two"><PrivatePics bucket="verification-docs" files={Object.entries(d.photos)} />
    <div class="facts blue"><b>We checked for you</b>{d.warnings.length ? d.warnings.map((w: string) => <p class="warn"><Icon n="warn" s={17} />{w}</p>) : <p class="good"><Icon n="check" s={17} />Nothing looks odd</p>}
      <p>Name on Plaza: <b>{d.title ?? 'None'}</b></p>{d.matric && <p>Matric number: <b>{d.matric}</b></p>}<p>Applying as: <b>{d.kind === 'host' ? 'Host or landlord' : 'Student'}</b></p></div></div>;
  if (j.type === 'report') return <div class="two">{safeLink(d.photo) ? <Pic src={d.photo} size={260} /> : null}<div class="facts blue"><b>{people(d.people)} said</b>
    {d.said.slice(0, 8).map((s: Row) => <p><b>{reasons[s.reason] ?? s.reason}</b>{s.details && <> “{s.details}”</>}<small>{s.by}, {ago(s.at)}</small></p>)}
    {d.gone && <p class="warn"><Icon n="warn" s={17} />The post has already been deleted</p>}{d.earlier > 0 && <p class="warn"><Icon n="warn" s={17} />{people(d.earlier, 'earlier post', 'earlier posts')} of theirs taken down after reports</p>}
    {d.tickets > 0 && <p class="warn"><Icon n="warn" s={17} />{people(d.tickets, 'paid ticket', 'paid tickets')} sold. Those people will need refunds.</p>}{d.price > 0 && <p>Price: <b>{naira(d.price)}</b></p>}</div></div>;
  if (j.type === 'post') return <div class="two">{safeLink(d.photo) ? <Pic src={d.photo} size={260} /> : null}<div class="facts blue"><p>{d.about || 'No description.'}</p>{d.fee_paid > 0 && <p>They paid <b>{naira(d.fee_paid)}</b> to post.</p>}<p>By <b>{d.owner_name ?? 'someone'}</b></p></div></div>;
  if (j.type === 'paper') return <Paper d={d} />;
  return <div class="facts blue"><p><b>{d.title}</b> on {day(d.event_date)}</p><p>{people(d.tickets, 'ticket', 'tickets')} sold for {naira(d.gross)}. Plaza keeps {naira(d.plaza_share)} ({Number(d.percent)}%).</p><p>Send <b>{naira(d.owed)}</b> to</p><p class="bank">{d.account_number}<small>{d.account_name}, {d.bank}</small></p>
    {d.bank_changed && Date.now() - +new Date(d.bank_changed) < 3 * 864e5 && <p class="warn"><Icon n="warn" s={17} />These bank details are less than 3 days old. Call {d.phone ?? 'them'} before you pay.</p>}{!d.verified && <p class="warn"><Icon n="warn" s={17} />The organizer isn’t verified</p>}{d.suspended && <p class="warn"><Icon n="warn" s={17} />The organizer is suspended</p>}</div>;
}

const drafts = new Map<string, string>();
const checks = /\[check: ([^\]\n]*?) ¦ ([^\]\n]*?)\]/;
const side = (s: string) => s === 'nothing' ? '' : s.replaceAll('↵ ', '\n').replaceAll('⟦', '[').replaceAll('⟧', ']').replace(/(?<!\S)\?(?!\S)/g, '[unclear]');
function Paper({ d }: { d: Row }) {
  const typed = !!d.paper?.text, [text, setText] = useState(drafts.get(d.id) ?? d.paper?.text ?? ''), m = typed ? text.match(checks) : null;
  const put = (t: string) => { drafts.set(d.id, t); setText(t); };
  const f = safeLink(d.file_url);
  return <><p class="muted">{[d.session_year, d.semester, d.level && `${d.level} level`].filter(Boolean).join(', ')}{d.like_it > 0 && <b> The library already has {people(d.like_it, 'paper', 'papers')} for this course and session.</b>}</p>
    <div class="two">{d.paper?.photos?.length > 0 && <PrivatePics bucket="paper-photos" files={d.paper.photos.map((p: string, i: number) => [`Photo ${i + 1}`, p])} />}
      <div class="grow">{typed && <>{m && <div class="facts blue"><b>The two readings differ here</b><div class="chips"><button class="chip" onClick={() => put(text.replace(checks, () => side(m[1])))}>{m[1]}</button><button class="chip" onClick={() => put(text.replace(checks, () => side(m[2])))}>{m[2]}</button></div></div>}
        <label class="field">Typed paper. Fix anything that differs from the photo.<textarea class="paper" rows={12} value={text} onInput={(e) => put(e.currentTarget.value)} /></label></>}
        {f && <a class="btn" href={f} target="_blank" rel="noreferrer noopener">Open the file</a>}</div></div></>;
}
const b64 = (b: Blob) => new Promise<string>((ok, no) => { const r = new FileReader(); r.onload = () => ok(String(r.result).split(',')[1]); r.onerror = no; r.readAsDataURL(b); });
async function approvePaper(d: Row) {
  let made: Row = {};
  if (d.paper?.text) {
    const text = drafts.get(d.id) ?? d.paper.text;
    if (/\[check\b|¦|\[unclear\]/i.test(text)) throw new Error('settle');
    const pics = await Promise.all(d.paper.photos.map((p: string) => privateFile('paper-photos', p).then(b64)));
    const r = await fn('process-academic-material', { fileName: `${d.course_code}.jpg`, fileBase64: pics[0], fileType: 'image/jpeg', extraPages: pics.slice(1), uploaderName: d.uploader_name, campusId: d.campus_id, allowDuplicate: true, typeOut: true, paperText: text, drawings: d.paper.drawings ?? [],
      details: { courseCode: d.course_code, courseTitle: d.course_title, faculty: d.faculty, department: d.department, level: d.level, sessionYear: d.session_year, semester: d.semester, materialType: d.material_type } });
    if (!r.success) throw new Error('make');
    made = { file_url: r.processedFileUrl, file_format: 'PDF', file_size: r.fileSize, file_hash: r.fileHash, content_text: r.extractedMetadata?.transcribedQuestions ?? r.paperText, paper: r.paper };
  }
  await rpc('console_decide_paper', { p_id: d.id, p_made: made });
}

export function Desk({ campus, me }: { campus: string | null; me: Row }) {
  const q = useLoad<Row[]>('console_desk', { p_campus: campus }), w = useLoad('console_waiting', { p_campus: campus });
  const [gone, setGone] = useState<Set<string>>(new Set()), [later, setLater] = useState<string[]>([]), [ask, setAsk] = useState<'' | 'refuse' | 'suspend' | 'pay'>(''), [why, setWhy] = useState(''), [ref, setRef] = useState(''), [busy, setBusy] = useState(false), [leaving, setLeaving] = useState('');
  const [only, setOnly] = useState('');
  const all = (q.data ?? []).filter((j) => !gone.has(j.key)), list = all.filter((j) => !only || j.type === only).sort((a, b) => later.indexOf(a.key) - later.indexOf(b.key));
  const j = list[0], d = j?.data, done = (w.data?.done_today ?? 0) as number, admin = me.role !== 'moderator';
  const total = all.length + done;
  const card = useRef<HTMLDivElement>(null), drag = useRef<{ x: number; y: number; go: boolean } | null>(null);
  const mine = j?.person?.id === me.id;
  const canRefuse = j && !mine && (j.type === 'report' ? d.kind !== 'user' && !d.gone && (admin || d.kind !== 'study') : j.type !== 'payout');

  useEffect(() => { setAsk(''); setWhy(''); setRef(''); }, [j?.key]);
  const finish = (key: string, way: string, words: string) => { setLeaving(way); setTimeout(() => { setGone((g) => new Set(g).add(key)); setLeaving(''); }, 220); toast(words); refresh('console_waiting'); refresh('console_home'); };
  const yes = async () => {
    if (!j || busy) return;
    if (j.type === 'payout') return setAsk('pay');
    setBusy(true);
    try {
      if (j.type === 'report') await rpc('decide_report', { p_kind: d.kind, p_id: d.id, p_action: 'nothing', p_note: null });
      if (j.type === 'id') await rpc('console_decide_id', { p_user: d.id, p_ok: true, p_seen: d.seen });
      if (j.type === 'post') await rpc('review_post', { p_section: d.section, p_post: d.id, p_approve: true, p_reason: null });
      if (j.type === 'paper') await approvePaper(d);
      finish(j.key, 'right', j.type === 'id' ? 'Verified' : j.type === 'report' ? 'Closed. It stays up.' : 'It’s live');
    } catch (e) {
      const t = e instanceof Error ? e.message : '';
      toast(t === 'settle' ? 'Settle the marked places in the typed paper first.' : t === 'make' ? 'The clean paper couldn’t be made. Try again.' : say(e), true);
      if (/already/i.test(t)) q.retry();
    } finally { setBusy(false); }
  };
  const no = async (action: string) => {
    if (j.type === 'report') await rpc('decide_report', { p_kind: d.kind, p_id: d.id, p_action: action, p_note: why });
    if (j.type === 'id') await rpc('console_decide_id', { p_user: d.id, p_ok: false, p_reason: why, p_seen: d.seen });
    if (j.type === 'post') await rpc('review_post', { p_section: d.section, p_post: d.id, p_approve: false, p_reason: why });
    if (j.type === 'paper') {
      await rpc('console_decide_paper', { p_id: d.id, p_made: null, p_reason: why });
      const same = (q.data ?? []).some((o) => o.type === 'paper' && o.key !== j.key && o.data.paper?.photos?.[0] === d.paper?.photos?.[0]);
      if (!same) await Promise.resolve(removeFiles('paper-photos', d.paper?.photos ?? [])).catch(() => {}); // a leftover private photo is harmless
    }
    finish(j.key, 'left', action === 'suspend' ? 'Suspended' : j.type === 'report' ? 'Taken down' : 'Refused. We told them why.');
  };
  useEffect(() => {
    const k = (e: KeyboardEvent) => {
      if (!j || ask || leaving || e.ctrlKey || e.metaKey || e.altKey || e.repeat || document.querySelector('dialog[open]') || /INPUT|TEXTAREA|SELECT/.test((e.target as HTMLElement).tagName)) return;
      const c = e.key.toLowerCase();
      if (c === 'a' && !mine) { e.preventDefault(); yes(); } else if (c === 'r' && canRefuse) { e.preventDefault(); setAsk('refuse'); } else if (c === 'l') setLater((x) => [...x.filter((y) => y !== j.key), j.key]);
    };
    addEventListener('keydown', k); return () => removeEventListener('keydown', k);
  });
  // Swiping is only for quick calls. IDs, papers and money need a tap.
  const swipe = !mine && (j?.type === 'report' || j?.type === 'post');
  const move = (e: PointerEvent) => { const g = drag.current, el = card.current; if (!g || !el) return; const x = e.clientX - g.x, y = e.clientY - g.y; if (!g.go && Math.abs(x) < 12) return; if (!g.go && Math.abs(y) > Math.abs(x)) { drag.current = null; return; } g.go = true; el.style.transition = 'none'; el.style.transform = `translateX(${x}px) rotate(${x / 40}deg)`; };
  const drop = (e: PointerEvent) => { const g = drag.current, el = card.current; drag.current = null; if (!g?.go || !el) return; const x = e.clientX - g.x; el.style.transition = ''; el.style.transform = ''; if (e.type === 'pointercancel') return; if (x > el.offsetWidth * 0.38) yes(); else if (x < -el.offsetWidth * 0.3 && canRefuse) setAsk('refuse'); };

  const words = !j ? ['', ''] : j.type === 'id' ? ['Yes, verify', 'Refuse'] : j.type === 'report' ? [d.kind === 'user' ? 'No problem' : 'Keep it up', 'Take down'] : j.type === 'payout' ? ['I’ve sent it', ''] : ['Yes, publish', 'Refuse'];
  const counts: Row = {}; all.forEach((x) => { counts[x.type] = (counts[x.type] ?? 0) + 1; });
  return <Wait q={q}><div class="desk"><div class="mainc">
    <h1>{all.length ? `${all.length} left.${done ? ` You’ve cleared ${done} today.` : ''}` : 'All clear'}</h1>
    <div class="bar" role="progressbar" aria-label="Cleared today" aria-valuenow={done} aria-valuemax={total}><i style={{ width: `${total ? (done / total) * 100 : 100}%` }} /></div>
    {Object.keys(counts).length > 1 && <div class="chips scroll">{[['', 'Everything'], ...Object.keys(counts).map((k) => [k, `${names[k]} ${counts[k]}`])].map(([k, t]) => <button class={only === k ? 'chip on' : 'chip'} aria-pressed={only === k} onClick={() => setOnly(k)}>{t}</button>)}</div>}
    {j ? <><div class={`deck${list.length > 1 ? ' two2' : ''}${list.length > 2 ? ' three' : ''}`}><div key={j.key} ref={card} class={`card job ${leaving} ${swipe ? 'swipe' : ''}`} onPointerDown={(e) => { if (swipe && e.pointerType === 'touch') drag.current = { x: e.clientX, y: e.clientY, go: false }; }} onPointerMove={move} onPointerUp={drop} onPointerCancel={drop}>
      <div class="row wrap"><span class="tag" style={{ background: tint[j.type] }}>{names[j.type]}</span>{(d.kind ?? d.section) && kinds[d.kind ?? d.section] && <Tag k={d.kind ?? d.section} />}<small class="grow">{j.type === 'payout' ? '' : ago(j.at)}</small>{j.data.campus_id && !campus && <small>{me.campuses.find((c: Row) => c.id === j.data.campus_id)?.short}</small>}</div>
      <h2 class="ask">{question(j)}</h2><Body j={j} />
      {mine ? <p class="warn"><Icon n="warn" s={17} />This is about you, so someone else on the team has to decide.</p> : null}
      <div class="acts"><button class="btn big green" disabled={busy || mine} onClick={yes}>{busy ? 'One moment…' : words[0]}<kbd>A</kbd></button>
        {canRefuse && <button class="btn big pink" disabled={busy} onClick={() => setAsk('refuse')}>{words[1]}<kbd>R</kbd></button>}
        {j.type === 'report' && admin && !mine && !d.owner_staff && !d.owner_suspended && d.owner_id && <button class="btn big pink" disabled={busy} onClick={() => setAsk('suspend')}>Suspend</button>}
        {list.length > 1 && <button class="btn big" onClick={() => setLater((x) => [...x.filter((y) => y !== j.key), j.key])}>Later<kbd>L</kbd></button>}</div></div></div>
      {list.length > 1 && <div class="next">{list.slice(1, 3).map((x, i) => <button class="card row" onClick={() => setLater((l) => [...l, ...list.slice(0, i + 1).map((y) => y.key)])}><Pic src={x.data.photo ?? x.person?.photo} name={x.data.title} size={52} /><span class="grow"><b>{i ? 'Then' : 'Next'}: {x.data.title ?? x.data.organizer}</b><small>{names[x.type]}{x.person && `, ${x.person.name}`}</small></span></button>)}</div>}</>
      : <Clear done={done} />}
  </div>
    <aside><AboutPerson p={j?.person} /><Now campus={campus} /></aside></div>
    {ask === 'pay' && <Ask title={`${naira(d.owed)} to ${d.organizer}`} button="Record the payment" close={() => setAsk('')} ready={ref.trim().length > 3} note="Send the money in your bank app first, then type the reference it gives you." send={async () => { await rpc('mark_paid_out', { p_event: d.event_id, p_amount: d.owed, p_number: d.account_number, p_bank_reference: ref }); finish(j.key, 'right', 'Payment recorded'); refresh('console_money'); }}><Field label="Bank transfer reference" value={ref} set={setRef} autofocus /></Ask>}
    {(ask === 'refuse' || ask === 'suspend') && <Ask title={ask === 'suspend' ? `Suspend ${d.owner_name ?? 'this person'}?` : j.type === 'report' ? 'Take it down?' : 'Refuse?'} danger button={ask === 'suspend' ? 'Suspend' : words[1]} close={() => setAsk('')} ready={!!why.trim()} send={() => no(ask === 'suspend' ? 'suspend' : 'take_down')}
      note={ask === 'suspend' ? 'They can’t post any more, and this post comes down.' : j.type === 'post' && d.fee_paid ? `They paid ${naira(d.fee_paid)}. If you refuse, refund it in Paystack.` : undefined}><Reason value={why} set={setWhy} ideas={ideas[j.type]} /></Ask>}
  </Wait>;
}
const colours = ['#FFC55C', '#8EC5FF', '#FFA9CF', '#7FE0C8', '#C9B2FF', '#FF9F8A'];
const Clear = ({ done }: { done: number }) => <div class="card clear"><div class="bits" aria-hidden="true">{Array.from({ length: 28 }, (_, i) => <i style={{ left: `${(i * 37) % 100}%`, background: colours[i % 6], animationDelay: `${(i % 7) * 0.09}s`, rotate: `${i * 47}deg` }} />)}</div><h2>Nothing needs you</h2><p>{done ? `You cleared ${people(done, 'thing', 'things')} today.` : 'New reports, IDs and posts will show up here.'}</p><a class="btn dark" href="#/home">See what’s happening</a></div>;
export const AboutPerson = ({ p }: { p?: Row }) => p ? <div class="card pad"><Person p={p} sub={p.suspended ? 'Suspended' : 'Open their page'} />{[['Joined', ago(p.joined)], ['Live posts', num(p.posts)], ['Reports', p.reports ? `${p.reports}${p.acted ? `, ${p.acted} acted on` : ''}` : 'None'], ['Reviews', p.reviews ? `${Number(p.rating)} from ${p.reviews}` : 'None yet'], ['Chats started this week', num(p.chats_week)]].map(([a, b]) => <div class="line"><small>{a}</small><b>{b}</b></div>)}</div> : null;
export function Now({ campus }: { campus: string | null }) {
  const q = useLoad('console_home', { p_campus: campus }), h = q.data;
  return h ? <><h3>Plaza right now</h3><div class="tiles">{Object.entries(kinds).map(([k, v]: [string, any]) => <a class="tile" style={{ background: v.color }} href={`#/posts?kind=${k}`}><span class="n">{num(h.live[k])}</span>{v.many}{h.sections[k] && h.sections[k] !== 'on' && <small>{{ soon: 'Opening soon', testers: 'Testers only', off: 'Off' }[h.sections[k] as string]}</small>}</a>)}</div></> : null;
}
