import Image from "next/image";
import { APP_URL, img, type Person } from "@/lib/data";

export function Gallery({ photos, alt }: { photos: string[]; alt: string }) {
  if (!photos.length) return <div className="hero" />;
  return (
    <>
      <div className="hero">
        <Image unoptimized src={img(photos[0], 800)!} alt={alt} fill priority sizes="(max-width: 720px) 100vw, 720px" />
      </div>
      {photos.length > 1 && (
        <div className="thumbs">
          {photos.slice(0, 8).map((p, i) => (
            <a key={i} href={img(p, 1600)!} target="_blank" rel="noopener">
              <Image unoptimized src={img(p, 160)!} alt="" fill sizes="72px" />
            </a>
          ))}
        </div>
      )}
    </>
  );
}

export function Who({ label, p, fallback, shop }: { label: string; p: Person | null; fallback?: string | null; shop?: string | null }) {
  const name = p?.full_name || fallback || "Plaza member";
  const initials = name.split(/\s+/).slice(0, 2).map((s) => s[0]?.toUpperCase()).join("");
  const card = (
    <div className="card who">
      <div className="avatar">
        {p?.avatar_url ? <Image unoptimized src={img(p.avatar_url, 160)!} alt="" fill sizes="44px" /> : initials}
      </div>
      <div>
        <div style={{ fontWeight: 700 }}>{name}{p?.is_verified ? " ✓" : ""}</div>
        <div style={{ color: "var(--muted)", fontSize: 14 }}>{label}{p?.is_verified ? " · Verified" : ""}</div>
      </div>
      {shop && <span className="more">See everything ›</span>}
    </div>
  );
  return shop ? <a className="plain" href={`/shop/${shop}`}>{card}</a> : card;
}

/** Sticky "Open in Plaza" bar. The app path matches the Flutter router. */
export function OpenInApp({ path, label }: { path: string; label: string }) {
  return (
    <div className="cta">
      <a className="btn" href={`${APP_URL}${path}`}>{label}</a>
      <p className="note">Chat, save and pay safely inside Plaza. Contact details are shared only in the app.</p>
    </div>
  );
}

const REASON: Record<string, string> = {
  rented: "Someone has already rented it.",
  sold: "It has been sold.",
  pending_approval: "It's waiting for approval and isn't public yet.",
  delisted: "The owner has taken it down.",
};

export function Gone({ what, status }: { what: string; status?: string | null }) {
  return (
    <div className="gone">
      <h1>This {what} is {status === "pending_approval" ? "not live yet" : "no longer available"}</h1>
      <p className="meta" style={{ justifyContent: "center" }}>{REASON[status ?? ""] ?? "It may have been taken, sold or removed."}</p>
      <p style={{ marginTop: 24 }}><a className="btn" href={APP_URL}>Browse Plaza</a></p>
    </div>
  );
}
