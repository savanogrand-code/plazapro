import type { ComponentChildren } from 'preact';
import { useEffect, useRef, useState } from 'preact/hooks';
import { say, type Row } from './api';

export const kinds: Row = {
  housing: { one: 'Lodge', many: 'Lodges', color: '#8EC5FF' }, market: { one: 'Item', many: 'Market', color: '#FFC55C' }, roommates: { one: 'Roommate post', many: 'Roommates', color: '#FFA9CF' },
  events: { one: 'Event', many: 'Events', color: '#C9B2FF' }, services: { one: 'Service', many: 'Services', color: '#7FE0C8' }, food: { one: 'Kitchen', many: 'Kitchens', color: '#FF9F8A' }, study: { one: 'Paper', many: 'Papers', color: '#C5D86D' }, wanted: { one: 'Wanted', many: 'Wanted', color: '#FF9EC7' }, moving: { one: 'Moving out sale', many: 'Moving out sales', color: '#7FD8D2' },
};
export const states: Row = { live: 'Live', waiting: 'Waiting', down: 'Taken down', closed: 'Closed' };
export const roles: Row = { super_admin: 'Super admin', admin: 'Admin', moderator: 'Moderator', student: 'Student', landlord: 'Host', both: 'Student and host', user: 'Not a student' };
export const reasons: Row = { scam: 'Looks like a scam', fake: 'Not what it says it is', money: 'Asked for money before meeting', gone: 'No longer available', rude: 'Insults or threats', wrong: 'Wrong or can’t be read', banned: 'Illegal, dangerous or not allowed', other: 'Something else' };

export const naira = (n: unknown) => '₦' + Number(n ?? 0).toLocaleString('en-NG');
export const num = (n: unknown) => Number(n ?? 0).toLocaleString('en-NG');
export const people = (n: number, one = 'person', many = 'people') => `${num(n)} ${n === 1 ? one : many}`;
export const day = (t?: string | null) => t ? new Date(t).toLocaleDateString('en-NG', { day: 'numeric', month: 'short', year: new Date(t).getFullYear() === new Date().getFullYear() ? undefined : 'numeric' }) : '';
export const when = (t?: string | null) => t ? `${day(t)}, ${new Date(t).toLocaleTimeString('en-NG', { hour: '2-digit', minute: '2-digit' })}` : '';
export const ago = (t?: string | null) => {
  if (!t) return 'Never';
  const m = Math.floor((Date.now() - +new Date(t)) / 6e4);
  if (m < 1) return 'Just now';
  if (m < 60) return `${m} min ago`;
  if (m < 1440) return people(Math.floor(m / 60), 'hour', 'hours') + ' ago';
  if (m < 10080) return m < 2880 ? 'Yesterday' : `${Math.floor(m / 1440)} days ago`;
  return day(t);
};
export const safeLink = (u?: string | null) => u && /^https:\/\//.test(u) ? u : undefined;

/** A post's video in a small copy, with a picture from it. Only from the places Plaza keeps videos. */
export const videoOf = (u?: string | null): { src: string; poster?: string } | undefined => {
  const cdn = 'https://res.cloudinary.com/drjomxmbv/video/upload/';
  if (!u || /[?#\s]|\.\./.test(u)) return;
  if (u.startsWith(cdn)) { const name = u.slice(cdn.length).replace(/\.\w+$/, ''); return { src: `${cdn}f_mp4,vc_h264,q_auto,c_limit,w_720,h_1280/${name}.mp4`, poster: `${cdn}so_1,f_jpg,q_auto,c_limit,w_640/${name}.jpg` }; }
  if (u.startsWith('https://api.plazapro.shop/storage/v1/object/public/listing-')) return { src: u };
};

const paths: Row = {
  home: 'M3 11 12 4l9 7v9h-6v-6H9v6H3z', queue: 'M4 5h16v10h-5l-1 3h-4l-1-3H4z', people: 'M9 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7zm-6 9c0-4 3-6 6-6s6 2 6 6zm13-9a3 3 0 1 0-1-5.8M17 14c2.5.4 4 2.4 4 6', posts: 'M4 4h7v7H4zM13 4h7v7h-7zM4 13h7v7H4zM13 13h7v7h-7z',
  money: 'M3 6h18v12H3zM12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6z', messages: 'M4 10v4h3l8 5V5L7 10zM18 9c1 2 1 4 0 6', controls: 'M4 7h9M17 7h3M4 17h3M11 17h9M15 5v4M9 15v4', team: 'M12 3l8 3v6c0 5-4 8-8 9-4-1-8-4-8-9V6zM9 12l2 2 4-4', log: 'M5 4h14v16H5zM8 9h8M8 13h8M8 17h5',
  find: 'M11 18a7 7 0 1 0 0-14 7 7 0 0 0 0 14zM16 16l5 5', x: 'M6 6l12 12M18 6L6 18', check: 'M5 12l5 5 9-10', warn: 'M12 4l9 16H3zM12 10v4M12 17v.1', more: 'M4.5 12a.5.5 0 1 0 1 0 .5.5 0 1 0-1 0M11.5 12a.5.5 0 1 0 1 0 .5.5 0 1 0-1 0M18.5 12a.5.5 0 1 0 1 0 .5.5 0 1 0-1 0', back: 'M15 5l-7 7 7 7', out: 'M14 4H5v16h9M11 12h10M17 8l4 4-4 4',
};
export const Icon = ({ n, s = 20 }: { n: string; s?: number }) => <svg width={s} height={s} viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true"><path d={paths[n]} /></svg>;

const small = (u: string, w: number) => u.includes('res.cloudinary.com') ? u.replace('/upload/', `/upload/c_fill,f_auto,q_auto,w_${w * 2},h_${w * 2}/`) : u;
export function Pic({ src, name, size = 44, round }: { src?: string | null; name?: string | null; size?: number; round?: boolean }) {
  const [bad, setBad] = useState(false);
  useEffect(() => setBad(false), [src]);
  const st = { width: `${size}px`, height: `${size}px`, borderRadius: round ? '50%' : `${Math.min(size / 4, 20)}px`, fontSize: `${size / 2.4}px` };
  return safeLink(src) && !bad ? <img class="pic" style={st} src={small(src!, size)} alt="" loading="lazy" onError={() => setBad(true)} /> : <span class="pic blank" style={st} aria-hidden="true">{(name ?? '?').trim().charAt(0).toUpperCase() || '?'}</span>;
}
export const Tag = ({ k }: { k: string }) => <span class="tag" style={{ background: kinds[k]?.color ?? '#D5DEEB' }}>{kinds[k]?.one ?? 'Person'}</span>;
export const Person = ({ p, sub }: { p: Row; sub?: ComponentChildren }) => <a class="row who" href={`#/people/${p.id}`}><Pic src={p.photo} name={p.name} round /><span class="grow"><b>{p.name ?? 'No name'}{p.verified && <span class="ver" title="Verified"><Icon n="check" s={13} /></span>}</b><small>{sub}</small></span></a>;

export const Wait = ({ q, children }: { q: { data: unknown; error: string; retry: () => void }; children: ComponentChildren }) =>
  q.error && q.data === undefined ? <div class="card pad mid"><p>{q.error}</p><button class="btn" onClick={q.retry}>Try again</button></div> : q.data === undefined ? <div class="card pad"><div class="sk" /><div class="sk" /><div class="sk short" /></div> : <>{children}</>;

let showToast = (_: string, __?: boolean) => {};
export const toast = (t: string, bad = false) => showToast(t, bad);
export function Toasts() {
  const [t, set] = useState<{ t: string; bad: boolean } | null>(null), timer = useRef(0);
  showToast = (x, bad = false) => { set({ t: x, bad }); clearTimeout(timer.current); timer.current = window.setTimeout(() => set(null), bad ? 7000 : 3200); };
  return <div class="toasts" role="status">{t && <div class={t.bad ? 'toast bad' : 'toast'}>{t.t}</div>}</div>;
}

export function Sheet({ title, close, children, wide }: { title: string; close: () => void; children: ComponentChildren; wide?: boolean }) {
  const r = useRef<HTMLDialogElement>(null);
  useEffect(() => { const d = r.current!, from = document.activeElement as HTMLElement | null; d.showModal(); return () => { d.close(); from?.focus?.(); }; }, []);
  return <dialog ref={r} class={wide ? 'wide' : ''} aria-label={title} onCancel={(e) => { e.preventDefault(); close(); }} onMouseDown={(e) => { if (e.target === r.current) close(); }}>
    <div class="inside"><div class="row"><h2 class="grow">{title}</h2><button class="icon" aria-label="Close" onClick={close}><Icon n="x" /></button></div>{children}</div></dialog>;
}

/** A form in a sheet: shows the server's own words when it says no, and never sends twice. */
export function Ask({ title, note, button, danger, close, send, children, ready = true }: { title: string; note?: ComponentChildren; button: string; danger?: boolean; close: () => void; send: () => Promise<unknown>; children?: ComponentChildren; ready?: boolean }) {
  const [busy, setBusy] = useState(false), [error, setError] = useState('');
  return <Sheet title={title} close={close}><form onSubmit={async (e) => { e.preventDefault(); if (busy || !ready) return; setBusy(true); setError(''); try { await send(); close(); } catch (x) { setError(say(x)); setBusy(false); } }}>
    {note && <p class="note">{note}</p>}{children}{error && <p class="error" role="alert">{error}</p>}
    <div class="row end"><button type="button" class="btn" onClick={close}>Cancel</button><button class={danger ? 'btn red' : 'btn dark'} disabled={busy || !ready}>{busy ? 'One moment…' : button}</button></div></form></Sheet>;
}
export function Reason({ value, set, ideas = [] }: { value: string; set: (v: string) => void; ideas?: string[] }) {
  return <><div class="chips">{ideas.map((i) => <button type="button" class={value === i ? 'chip on' : 'chip'} onClick={() => set(i)}>{i}</button>)}</div>
    <label class="field">Reason they will see<textarea rows={3} maxLength={300} value={value} onInput={(e) => set(e.currentTarget.value)} /></label></>;
}
export const Field = ({ label, value, set, type = 'text', hint, ...rest }: { label: string; value: string | number; set: (v: string) => void; type?: string; hint?: string } & Row) => <label class="field">{label}<input type={type as 'text'} value={value} onInput={(e) => set(e.currentTarget.value)} {...rest} />{hint && <small>{hint}</small>}</label>;
export const Pick = ({ label, value, set, of }: { label: string; value: string; set: (v: string) => void; of: Row }) => <label class="field">{label}<select value={value} onChange={(e) => set(e.currentTarget.value)}>{Object.entries(of).map(([k, v]) => <option value={k}>{v}</option>)}</select></label>;
export const Chips = ({ value, set, of, label }: { value: string; set: (v: string) => void; of: Row; label: string }) => <div class="chips scroll" role="group" aria-label={label}>{Object.entries(of).map(([k, v]) => <button class={value === k ? 'chip on' : 'chip'} aria-pressed={value === k} onClick={() => set(k)}>{v}</button>)}</div>;

/** One measure over time. Hover, touch or tab for each value; the numbers are also a table. */
export function Bars({ title, rows, show = num }: { title: string; rows: { label: string; n: number }[]; show?: (n: unknown) => string }) {
  const [at, setAt] = useState(-1), max = Math.max(1, ...rows.map((r) => r.n)), r = rows[at];
  return <figure class="bars"><figcaption class="row"><b class="grow">{title}</b><small>{r ? `${r.label}: ${show(r.n)}` : `${show(rows.reduce((a, x) => a + x.n, 0))} in all`}</small></figcaption>
    <div class="plot" onMouseLeave={() => setAt(-1)} aria-hidden="true">{rows.map((x, i) => <span class={i === at ? 'on' : ''} onMouseEnter={() => setAt(i)} onTouchStart={() => setAt(i)}><i style={{ height: x.n ? `max(3px, ${(x.n / max) * 100}%)` : '1px' }} /></span>)}</div>
    <div class="row axis" aria-hidden="true"><small class="grow">{rows[0]?.label}</small><small>{rows.at(-1)?.label}</small></div>
    <details><summary>See the numbers</summary><table><tbody>{rows.map((x) => <tr><td>{x.label}</td><td>{show(x.n)}</td></tr>)}</tbody></table></details></figure>;
}
