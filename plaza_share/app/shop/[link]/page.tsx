import type { Metadata } from "next";
import Image from "next/image";
import { notFound } from "next/navigation";
import { APP_URL, clip, getShop, img, listed, ogImage } from "@/lib/data";
import { Grid, Icon } from "@/app/ui";

type P = { params: Promise<{ link: string }> };
export const revalidate = 300;
export const generateStaticParams = () => [];

const nameOf = (n: string | null) => n?.trim() || "Plaza member";

export async function generateMetadata({ params }: P): Promise<Metadata> {
  const s = await getShop((await params).link);
  if (!s) return { title: "Shop not found" };
  const name = nameOf(s.full_name), n = s.posts.length, path = `/shop/${s.link ?? s.id}`;
  const description = clip(s.bio) || (n ? `${n} ${n === 1 ? "thing" : "things"} for sale or rent: ${clip(s.posts.slice(0, 3).map((p) => p.title).join(", "), 110)}` : `${name} is on Plaza.`);
  // Search engines only get shops whose owner chose a link to share
  return { title: name, description, robots: listed(!!s.link && n > 0), alternates: { canonical: path }, openGraph: { title: `${name} on Plaza`, description, url: path, images: ogImage(s.posts.find((p) => p.photo)?.photo, `/og?t=${encodeURIComponent(name)}`) } };
}

export default async function Page({ params }: P) {
  const s = await getShop((await params).link);
  if (!s) notFound();
  const name = nameOf(s.full_name), app = `${APP_URL}/shop/${s.link ?? s.id}`;
  return (
    <main>
      <div className="shop">
        <div className="avatar">
          {s.avatar_url ? <Image unoptimized src={img(s.avatar_url, 320)!} alt="" fill sizes="96px" priority /> : name.split(/\s+/).slice(0, 2).map((x) => x[0]?.toUpperCase()).join("")}
        </div>
        <h1>{name}</h1>
        <div className="tags">
          {s.is_verified && <span className="tag ok"><Icon n="check" />Verified</span>}
          {s.stars && <span className="tag">★ {s.stars} from {s.reviews} {s.reviews === 1 ? "review" : "reviews"}</span>}
          {s.posts.length > 0 && <span className="tag">{s.posts.length} for sale or rent</span>}
        </div>
        {s.bio?.trim() && <p className="bio">{s.bio.trim()}</p>}
      </div>
      {s.posts.length ? <Grid posts={s.posts} /> : <p className="empty">Nothing listed right now.</p>}
      <div className="cta shopcta">
        <a className={s.whatsapp ? "btn wa" : "btn main"} href={app}>{s.whatsapp ? "Chat on WhatsApp" : "Open this shop in Plaza"}</a>
        <p className="note">{s.whatsapp ? "Sign in to Plaza first, so sellers don't get spam." : "Chat and save things inside Plaza."}</p>
      </div>
    </main>
  );
}
