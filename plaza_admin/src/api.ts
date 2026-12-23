import { AuthClient } from '@supabase/auth-js';
import { useEffect, useState } from 'preact/hooks';

const API = 'https://api.plazapro.shop';
const KEY = import.meta.env.VITE_SUPABASE_ANON_KEY as string; // public: the database rules decide what anyone can do
export const auth = new AuthClient({ url: `${API}/auth/v1`, headers: { apikey: KEY, Authorization: `Bearer ${KEY}` }, storageKey: 'plaza-admin', persistSession: true, autoRefreshToken: true, detectSessionInUrl: false });

export type Row = Record<string, any>;
export class Problem extends Error {
  constructor(message: string, readonly hint = '') { super(message); }
}
export const say = (e: unknown) => e instanceof Problem ? e.message : 'Something went wrong. Try again.';

let onLocked = () => {};
export const whenLocked = (f: () => void) => { onLocked = f; };

async function call(path: string, init: RequestInit = {}): Promise<Response> {
  const { data } = await auth.getSession();
  let r: Response;
  try {
    r = await fetch(API + path, { ...init, headers: { apikey: KEY, Authorization: `Bearer ${data.session?.access_token ?? KEY}`, 'Content-Type': 'application/json', ...init.headers } });
  } catch { throw new Problem('No connection. Check your internet and try again.'); }
  if (r.ok) return r;
  const j: Row = await r.json().catch(() => ({}));
  if (r.status === 401 || j.hint === 'second_step') onLocked();
  // Our own rules use these codes and explain themselves; anything else is a fault people can't act on
  const ours = ['P0001', '42501', '22023'].includes(j.code) && !/permission denied|row-level/.test(j.message ?? '');
  throw new Problem(ours ? j.message : typeof j.error === 'string' && path.startsWith('/functions') ? j.error : 'Something went wrong. Try again.', j.hint ?? '');
}
export const rpc = async <T = any>(name: string, args: Row = {}): Promise<T> => {
  const t = await (await call(`/rest/v1/rpc/${name}`, { method: 'POST', body: JSON.stringify(args) })).text();
  return (t ? JSON.parse(t) : null) as T;
};
export const fn = async (name: string, body: Row): Promise<Row> => (await call(`/functions/v1/${name}`, { method: 'POST', body: JSON.stringify(body) })).json();

const enc = (p: string) => p.split('/').map(encodeURIComponent).join('/');
/** A private file, fetched with this person's own rights. */
export const privateFile = async (bucket: string, path: string) => (await call(`/storage/v1/object/authenticated/${bucket}/${enc(path)}`)).blob();
export const removeFiles = (bucket: string, paths: string[]) => paths.length ? call(`/storage/v1/object/${bucket}`, { method: 'DELETE', body: JSON.stringify({ prefixes: paths }) }) : null;
export const listFiles = async (bucket: string, prefix: string): Promise<string[]> =>
  (await (await call(`/storage/v1/object/list/${bucket}`, { method: 'POST', body: JSON.stringify({ prefix, limit: 1000, offset: 0 }) })).json()).filter((f: Row) => f.id).map((f: Row) => `${prefix}/${f.name}`);

/** Loads once, shows what it had before while it checks again. */
const kept = new Map<string, unknown>();
const watchers = new Set<(prefix: string) => void>();
export const refresh = (prefix = '') => watchers.forEach((w) => w(prefix));
export const forget = () => kept.clear();
export function useLoad<T = any>(name: string | null, args: Row = {}) {
  const key = name && name + JSON.stringify(args);
  const [n, again] = useState(0), [error, setError] = useState('');
  const [, paint] = useState(0);
  useEffect(() => {
    const w = (p: string) => { if (key?.startsWith(p)) again((x) => x + 1); };
    watchers.add(w);
    return () => { watchers.delete(w); };
  }, [key]);
  useEffect(() => {
    if (!key) return;
    let on = true;
    setError('');
    rpc<T>(name!, args).then((d) => { if (!on) return; kept.set(key, d); paint((x) => x + 1); }, (e) => { if (on) setError(say(e)); });
    return () => { on = false; };
  }, [key, n]);
  return { data: (key ? kept.get(key) : undefined) as T | undefined, error, retry: () => again((x) => x + 1) };
}
