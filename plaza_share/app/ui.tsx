import Image from "next/image";
import { APP_URL, img, type Person, type ShopPost } from "@/lib/data";

const PATHS = {
  pin: "M12 21s7-6.2 7-11.5A7 7 0 0 0 5 9.500C5 14.800 12 21 12 21zM12 12a2.500 2.500 0 1 0 0-5 2.500 2.500 0 0 0 0 5z",
  date: "M5 5h14a1 1 0 0 1 1 1v13a1 1 0 0 1-1 1H5a1 1 0 0 1-1-1V6a1 1 0 0 1 1-1zM4 10h16M8 3v4M16 3v4",
  check: "M12 3l2.400 1.900 3-.2.700 3 2.500 1.800L19.500 12l1.100 2.500-2.500 1.800-.7 3-3-.2L12 21l-2.400-1.900-3 .2-.7-3-2.500-1.800L4.500 12 3.400 9.500l2.500-1.800.7-3 3 .2zM8.500 12l2.300 2.300 4.500-4.500",
};
export const Icon = ({ n }: { n: keyof typeof PATHS }) => <svg className="i" viewBox="0 0 24 24" aria-hidden="true"><path d={PATHS[n]} /></svg>;
const Verified = () => <span className="v" role="img" aria-label="Verified"><Icon n="check" /></span>;

/** Swipe through the photos; on a computer they scroll. */
export function Gallery({ photos, alt }: { photos: string[]; alt: string }) {
  if (!photos.length) return null;
  const all = photos.slice(0, 10);
  return (
    <div className="gallery" role="group" aria-label="Photos" tabIndex={all.length > 1 ? 0 : undefined}>
      {all.map((p, i) => (
        <a key={i} className="photo" href={img(p, 1600)!} target="_blank" rel="noopener">
          <Image unoptimized src={img(p, 800)!} alt={i ? `${alt}, photo ${i + 1}` : alt} fill priority={!i} sizes="(max-width: 900px) 92vw, 560px" />
          {all.length > 1 && <span className="count" aria-hidden="true">{i + 1} of {all.length}</span>}
        </a>
      ))}
    </div>
  );
}

/** A post's page: photos beside the words on a computer, above them on a phone. */
export const Post = ({ photos, alt, children, after }: { photos: string[]; alt: string; children: React.ReactNode; after?: React.ReactNode }) => (
  <main>
    <div className={photos.length ? "post" : "post plainpost"}>
      <Gallery photos={photos} alt={alt} />
      <div className="words">{children}</div>
    </div>
    {after}
  </main>
);

export const Tour = ({ video }: { video: { src: string; poster?: string } | null }) =>
  video && <section><h2>Video</h2><video className="tour" controls playsInline preload="none" poster={video.poster} src={video.src} /></section>;

export function Who({ label, p, fallback, shop }: { label: string; p: Person | null; fallback?: string | null; shop?: string | null }) {
  const name = p?.full_name || fallback || "Plaza member";
  const card = (
    <>
      <div className="avatar">
        {p?.avatar_url ? <Image unoptimized src={img(p.avatar_url, 160)!} alt="" fill sizes="48px" /> : name.split(/\s+/).slice(0, 2).map((s) => s[0]?.toUpperCase()).join("")}
      </div>
      <div className="grow">
        <b>{name}{p?.is_verified && <Verified />}</b>
        <small>{label}</small>
      </div>
      {shop && <span className="more">See everything</span>}
    </>
  );
  return shop ? <a className="who" href={`/shop/${shop}`}>{card}</a> : <div className="who">{card}</div>;
}

/** Stays at the bottom of the screen. The app path matches the Flutter router. */
export function OpenInApp({ path, label, note }: { path: string; label: string; note?: string }) {
  return (
    <div className="cta">
      <a className="btn main" href={`${APP_URL}${path}`}>{label}</a>
      {note && <p className="note">{note}</p>}
    </div>
  );
}

export const Grid = ({ posts }: { posts: ShopPost[] }) => (
  <div className="grid">
    {posts.map((p) => (
      <a key={p.path} href={p.path}>
        <div className="pic">{p.photo && <Image unoptimized src={img(p.photo, 480)!} alt="" fill sizes="(max-width: 620px) 46vw, 230px" />}</div>
        <b>{p.price}</b>
        <span>{p.title}</span>
        {p.place && <small>{p.place}</small>}
      </a>
    ))}
  </div>
);
export const More = ({ title, posts }: { title: string; posts: ShopPost[] }) => (posts.length ? <section className="moreposts"><h2>{title}</h2><Grid posts={posts} /></section> : null);

const REASON: Record<string, string> = {
  rented: "Someone has already rented it.",
  sold: "It has been sold.",
  pending_approval: "It's waiting for approval and isn't public yet.",
  delisted: "The owner has taken it down.",
};

export function Gone({ what, status }: { what: string; status?: string | null }) {
  return (
    <main className="gone">
      <h1>This {what} is {status === "pending_approval" ? "not live yet" : "no longer available"}</h1>
      <p>{REASON[status ?? ""] ?? "It may have been taken, sold or removed."}</p>
      <a className="btn main" href={APP_URL}>See what's on Plaza</a>
    </main>
  );
}
