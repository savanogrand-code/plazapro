import "server-only";

const URL_ = process.env.SUPABASE_URL ?? "https://api.plazapro.shop";
const KEY = process.env.SUPABASE_ANON_KEY ?? "";
export const SITE_URL = process.env.SITE_URL ?? "https://go.plazapro.shop";
export const APP_URL = process.env.APP_URL ?? "https://plazapro.shop";

const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

/** One row from PostgREST, cached 5 min. Only explicitly listed columns. */
async function one<T>(table: string, id: string, select: string): Promise<T | null> {
  if (!UUID.test(id)) return null;
  const res = await fetch(`${URL_}/rest/v1/${table}?id=eq.${id}&select=${encodeURIComponent(select)}&limit=1`, {
    headers: { apikey: KEY, Authorization: `Bearer ${KEY}`, Accept: "application/json" },
    next: { revalidate: 300, tags: [`${table}:${id}`] },
  });
  if (res.status >= 500) throw new Error(`The server answered ${res.status}`); // keep the page we have, not "gone"
  if (!res.ok) return null;
  const rows = (await res.json()) as T[];
  return rows[0] ?? null;
}

// Never select phone numbers, emails or anything private: these pages are public.
export type Person = { full_name: string | null; avatar_url: string | null; is_verified: boolean | null };
const PERSON = "full_name,avatar_url,is_verified";
/** The owner, asked for separately: the live database has no foreign key from posts to profiles, so they can't be embedded. */
const person = (id: string | null) => (id ? one<Person>("profiles", id, PERSON) : null);

export type Housing = {
  id: string; title: string; description: string | null; category: string | null; rent_amount: number | null;
  rent_period: string | null; address: string | null; location: string | null; amenities: string[] | null;
  photos: string[] | null; status: string; is_verified: boolean | null; room_type: string | null; lodge_name: string | null;
  campus_id: string | null; owner_id: string | null; video_url: string | null; owner: Person | null;
};
export const getHousing = async (id: string): Promise<Housing | null> => {
  const l = await one<Omit<Housing, "owner">>("listings", id,
    `id,title,description,category,rent_amount,rent_period,address,location,amenities,photos,status,is_verified,room_type,lodge_name,campus_id,owner_id,video_url`);
  return l && { ...l, owner: await person(l.owner_id) };
};

/** A room someone passes on: the last day the rent is paid for. Asked for separately, so the page works on a server that doesn't know these yet. */
export const takeoverDays = async (id: string) => {
  const t = await one<{ takeover_from: string | null; takeover_until: string | null }>("listings", id, "takeover_from,takeover_until").catch(() => null);
  return t?.takeover_until ? { from: t.takeover_from, until: t.takeover_until } : null;
};

export type Sale = {
  id: string; campus_id: string | null; pickup_day: string; area: string | null; note: string | null; state: string; left: number; sold: number; total: number;
  photos: string[]; names: string[]; all_price: number | null; user_id: string; name: string | null; photo: string | null; verified: boolean;
  items: { id: string; title: string; price: number | null; photos: string[] | null; status: string; created_at: string }[];
};
/** Someone's whole room for sale. Null once it's over: the database only answers while it's live. */
export async function getSale(id: string): Promise<Sale | null> {
  if (!UUID.test(id)) return null;
  const res = await fetch(`${URL_}/rest/v1/rpc/moving_one?p_id=${id}`, { headers: { apikey: KEY, Authorization: `Bearer ${KEY}`, Accept: "application/json" }, next: { revalidate: 300 } });
  if (res.status >= 500) throw new Error(`The server answered ${res.status}`);
  return res.ok ? ((await res.json()) as Sale | null) : null;
}

export type Item = {
  id: string; title: string; description: string | null; price: number | null; condition: string | null;
  category: string | null; photos: string[] | null; location_text: string | null; status: string; campus_id: string | null; seller_id: string | null; video_url: string | null; seller: Person | null;
};
export const getItem = async (id: string): Promise<Item | null> => {
  const i = await one<Omit<Item, "seller">>("marketplace_listings", id,
    `id,title,description,price,condition,category,photos,location_text,status,campus_id,seller_id,video_url`);
  return i && { ...i, seller: await person(i.seller_id) };
};

export type CampusEvent = {
  id: string; title: string; description: string | null; category: string | null; venue: string | null;
  event_date: string; time_string: string | null; banner_url: string | null; is_free: boolean; regular_price: number | null;
  vip_price: number | null; capacity: number | null; attendees_count: number | null; status: string | null;
  organizer_name: string | null; is_organizer_verified: boolean | null;
};
export const getEvent = (id: string) =>
  one<CampusEvent>("campus_events", id,
    "id,title,description,category,venue,event_date,time_string,banner_url,is_free,regular_price,vip_price,capacity,attendees_count,status,organizer_name,is_organizer_verified");

export type Service = {
  id: string; title: string; description: string | null; category: string | null; starting_price: number | null; location: string | null;
  portfolio_photos: string[] | null; status: string; provider_name: string | null; provider_avatar: string | null; is_provider_verified: boolean | null;
  packages: { title?: string; price?: number }[] | null;
};
export const getService = async (id: string) => {
  const s = await one<Service>("campus_services", id,
    "id,title,description,category,starting_price,location,portfolio_photos,status,provider_name,provider_avatar,is_provider_verified,packages");
  // The first app put the same stock picture on every service
  return s && { ...s, portfolio_photos: (s.portfolio_photos ?? []).filter((p) => !p.includes("unsplash.com")) };
};

export type Kitchen = {
  id: string; name: string; specialty: string | null; lodge_name: string | null; bio: string | null; avatar_url: string | null;
  delivery_fee: number | null; is_open_now: boolean | null; status: string;
};
export const getKitchen = (id: string) =>
  one<Kitchen>("kitchen_chefs", id, "id,name,specialty,lodge_name,bio,avatar_url,delivery_fee,is_open_now,status");

export type Paper = {
  id: string; course_code: string; course_title: string; department: string | null; level: string | null; session_year: string | null;
  semester: string | null; content_text: string | null; is_verified: boolean;
};
export const getPaper = (id: string) =>
  one<Paper>("academic_materials", id, "id,course_code,course_title,department,level,session_year,semester,content_text,is_verified");

/** "FULAFIA", or nothing. */
export async function campusName(id: string | null): Promise<string | null> {
  if (!id || !/^[\w-]{1,60}$/.test(id)) return null;
  const rows = await list<{ short_name: string | null }>(`campuses?id=eq.${id}&select=short_name`, 86400);
  return rows?.[0]?.short_name ?? null;
}

export type ShopPost = { path: string; title: string; price: string; photo: string | null; place: string | null; at: string };
export type Shop = Person & { id: string; link: string | null; whatsapp: boolean; bio: string | null; stars: string | null; reviews: number; posts: ShopPost[] };
/** Someone's shop, by the name they chose or their id. Whether they take WhatsApp messages, never the number: that's in the app, for people who signed in. */
export async function getShop(link: string): Promise<Shop | null> {
  const byId = UUID.test(link);
  if (!byId && !/^[a-z0-9-]{3,30}$/i.test(link)) return null;
  const res = await fetch(`${URL_}/rest/v1/rpc/shop?p=${encodeURIComponent(link.toLowerCase())}`, { headers: { apikey: KEY, Authorization: `Bearer ${KEY}`, Accept: "application/json" }, next: { revalidate: 300 } });
  if (res.status >= 500) throw new Error(`The server answered ${res.status}`);
  const s = res.ok ? ((await res.json()) as { id: string; link: string | null; whatsapp: boolean } | null) : byId ? { id: link, link: null, whatsapp: false } : null;
  if (!s) return null;
  const [who, homes, items, stars] = await Promise.all([
    one<Person & { bio: string | null }>("profiles", s.id, `${PERSON},bio`),
    list<{ id: string; title: string; rent_amount: number | null; rent_period: string | null; address: string | null; photos: string[] | null; created_at: string }>(
      `listings?owner_id=eq.${s.id}&status=eq.active&select=id,title,rent_amount,rent_period,address,photos,created_at&order=created_at.desc&limit=60`, 300),
    list<{ id: string; title: string; price: number | null; location_text: string | null; photos: string[] | null; created_at: string }>(
      `marketplace_listings?seller_id=eq.${s.id}&status=eq.active&select=id,title,price,location_text,photos,created_at&order=created_at.desc&limit=60`, 300),
    list<{ rating: number }>(`reviews?reviewee_id=eq.${s.id}&deal_id=not.is.null&select=rating&limit=1000`, 300),
  ]);
  if (!who) return null;
  if (!homes || !items) throw new Error("Couldn't list the shop"); // keep the page we have, not an empty shop
  const posts: ShopPost[] = [
    ...homes.map(homePost),
    ...items.map(itemPost),
  ].sort((a, b) => b.at.localeCompare(a.at));
  const n = stars?.length ?? 0;
  return { ...who, ...s, posts, reviews: n, stars: n ? (stars!.reduce((t, r) => t + r.rating, 0) / n).toFixed(1) : null };
}

const homePost = (h: { id: string; title: string; rent_amount: number | null; rent_period: string | null; address: string | null; photos: string[] | null; created_at: string }): ShopPost =>
  ({ path: `/housing/${h.id}`, title: h.title, price: `${naira(h.rent_amount)} ${period(h.rent_period)}`.trim(), photo: h.photos?.[0] ?? null, place: h.address, at: h.created_at });
const itemPost = (i: { id: string; title: string; price: number | null; location_text: string | null; photos: string[] | null; created_at: string }): ShopPost =>
  ({ path: `/market/${i.id}`, title: i.title, price: naira(i.price), photo: i.photos?.[0] ?? null, place: i.location_text, at: i.created_at });

/** Six other live posts on the same campus, the same kind first. None when the server can't say: the page works without them. */
export async function others(section: "housing" | "market", post: { id: string; campus_id: string | null; category: string | null }): Promise<ShopPost[]> {
  if (!post.campus_id || !/^[\w-]{1,60}$/.test(post.campus_id)) return [];
  const home = section === "housing";
  type Row = Parameters<typeof homePost>[0] & Parameters<typeof itemPost>[0] & { category: string | null };
  const rows = await list<Row>(`${home ? "listings" : "marketplace_listings"}?status=eq.active&campus_id=eq.${post.campus_id}&select=id,title,category,${home ? "rent_amount,rent_period,address" : "price,location_text"},photos,created_at&order=created_at.desc&limit=60`, 300);
  const rest = (rows ?? []).filter((r) => r.id !== post.id && r.photos?.length);
  return [...rest.filter((r) => r.category === post.category), ...rest.filter((r) => r.category !== post.category)].slice(0, 6).map(home ? homePost : itemPost);
}

/** Rows from PostgREST, or null when it can't be reached. */
async function list<T>(path: string, seconds: number): Promise<T[] | null> {
  try {
    const res = await fetch(`${URL_}/rest/v1/${path}`, { headers: { apikey: KEY, Authorization: `Bearer ${KEY}`, Accept: "application/json" }, next: { revalidate: seconds } });
    return res.ok ? ((await res.json()) as T[]) : null;
  } catch {
    return null;
  }
}

/** Every post that is live now, for search engines: where it is and when it last changed. The database only shows what visitors may see. */
export async function livePosts(): Promise<{ path: string; changed: string | null }[]> {
  const soon = new Date(Date.now() - 12 * 36e5).toISOString().slice(0, 13) + ":00:00Z";
  const from = [
    ["housing", "listings?status=eq.active"], ["market", "marketplace_listings?status=eq.active"], ["events", `campus_events?status=eq.active&event_date=gte.${soon}`],
    ["services", "campus_services?status=eq.active"], ["food", "kitchen_chefs?status=eq.active"], ["study", "academic_materials?is_verified=is.true"],
  ];
  const all = await Promise.all(from.map(async ([section, q]) => {
    const posts: { path: string; changed: string | null }[] = [];
    // The server gives at most 1,000 rows at a time
    for (let at = 0; at < 8000; at += 1000) {
      const rows = await list<{ id: string; created_at: string | null }>(`${q}&select=id,created_at&order=created_at.desc,id&limit=1000&offset=${at}`, 3600);
      // Better the old sitemap than one that says the posts are gone
      if (!rows) throw new Error(`Couldn't list ${section}`);
      posts.push(...rows.map((r) => ({ path: `/${section}/${r.id}`, changed: r.created_at })));
      if (rows.length < 1000) break;
    }
    return posts;
  }));
  return all.flat();
}

/** Sold, hidden and finished posts stay out of search engines. */
export const listed = (live: boolean) => (live ? undefined : { index: false });

// ── formatting ──
/** "Saturday 9 January", from 2027-01-09. */
export const dayOf = (d: string) => new Date(`${d.slice(0, 10)}T12:00:00Z`).toLocaleDateString("en-GB", { weekday: "long", day: "numeric", month: "long", timeZone: "UTC" });
export const naira = (n: number | null | undefined) =>
  n == null ? "" : "₦" + Math.round(n).toLocaleString("en-NG");
export const period = (p: string | null) =>
  ({ yearly: "/ year", annually: "/ year", monthly: "/ month", semester: "/ semester", session: "/ session", takeover: "for the time left" } as Record<string, string>)[p ?? ""] ?? "";
export const clip = (s: string | null | undefined, n = 155) => {
  const t = (s ?? "").replace(/\s+/g, " ").trim();
  return t.length > n ? t.slice(0, n - 1).trimEnd() + "…" : t;
};
/** Our photos, cut to size and in the lightest format the browser takes. Other hosts pass through. */
export const img = (url: string | null | undefined, w: number) => {
  if (!url) return null;
  if (url.includes("res.cloudinary.com") && url.includes("/upload/")) return url.replace("/upload/", `/upload/f_auto,${w <= 640 ? "q_auto:eco" : "q_auto"},c_limit,w_${w}/`);
  if (/^https:\/\/api\.plazapro\.shop\/storage\/v1\/object\/public\/[^?]+\.(jpe?g|png|webp|heic|gif)$/i.test(url))
    return `${url.replace("/object/public/", "/render/image/public/")}?width=${w}&quality=70&resize=contain`;
  return url;
};
/** "self_contained" reads "Self contained". */
export const plain = (s: string | null | undefined) => { const t = (s ?? "").replace(/_/g, " ").trim(); return t ? t[0].toUpperCase() + t.slice(1) : ""; };
/** A walkthrough in a size for phones, with a picture from it. Only from the places Plaza keeps videos. */
export const tour = (url: string | null | undefined) => {
  const cdn = "https://res.cloudinary.com/drjomxmbv/video/upload/";
  if (!url || /[?#\s]|\.\./.test(url)) return null;
  if (url.startsWith(cdn)) {
    const name = url.slice(cdn.length).replace(/\.\w+$/, "");
    return { src: `${cdn}f_mp4,vc_h264,q_auto,c_limit,w_720,h_1280/${name}.mp4`, poster: `${cdn}so_1,f_jpg,q_auto,c_limit,w_640/${name}.jpg` };
  }
  return url.startsWith("https://api.plazapro.shop/storage/v1/object/public/listing-") ? { src: url, poster: undefined } : null;
};
export const eventWhen = (iso: string, time?: string | null) => {
  const d = new Date(iso);
  const day = d.toLocaleDateString("en-NG", { weekday: "short", day: "numeric", month: "short", timeZone: "Africa/Lagos" });
  const t = time || d.toLocaleTimeString("en-NG", { hour: "numeric", minute: "2-digit", timeZone: "Africa/Lagos" });
  return `${day} · ${t}`;
};

/** 1200×630 share image (Cloudinary crop), or the generated card. */
export const ogImage = (url: string | null | undefined, fallbackPath: string) => {
  if (url && url.includes("res.cloudinary.com") && url.includes("/upload/"))
    return [{ url: url.replace("/upload/", "/upload/f_jpg,q_auto,c_fill,g_auto,w_1200,h_630/"), width: 1200, height: 630 }];
  if (url) return [{ url }];
  return [{ url: fallbackPath, width: 1200, height: 630 }];
};
