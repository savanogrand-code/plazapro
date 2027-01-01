import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { clip, dayOf, getSale, naira, ogImage, type Sale } from "@/lib/data";
import { Icon, More, OpenInApp, Post, Who } from "@/app/ui";

type P = { params: Promise<{ id: string }> };
export const revalidate = 300;
// None ahead of time: each page is kept from its first visit on
export const generateStaticParams = () => [];

const first = (s: Sale) => (s.name || "Someone").split(" ")[0];
const things = (s: Sale) => (s.left === 1 ? "1 thing" : `${s.left} things`);

export async function generateMetadata({ params }: P): Promise<Metadata> {
  const s = await getSale((await params).id);
  if (!s) return { title: "This sale is over" };
  const title = `${first(s)} is moving out · ${things(s)} for ${naira(s.all_price ?? s.total)}`;
  const description = clip(`${s.names.join(", ")}. Pickup ${dayOf(s.pickup_day)}${s.area ? `, ${s.area}` : ""}. ${s.note ?? ""}`);
  return { title, description, alternates: { canonical: `/sale/${s.id}` }, openGraph: { title, description, url: `/sale/${s.id}`, images: ogImage(s.photos[0], `/og?t=${encodeURIComponent(title)}`) } };
}

export default async function Page({ params }: P) {
  const s = await getSale((await params).id);
  if (!s) notFound();
  const posts = s.items.filter((i) => i.status === "active").map((i) => ({ path: `/market/${i.id}`, title: i.title, price: naira(i.price), photo: i.photos?.[0] ?? null, place: null, at: i.created_at }));
  const off = s.all_price ? s.total - s.all_price : 0;
  return (
    <Post photos={s.photos} alt={`Things from ${first(s)}'s room`} after={<More title="Take just one" posts={posts} />}>
      <p className="price">{naira(s.all_price ?? s.total)} <small>for everything</small></p>
      <h1>{first(s)} is moving out</h1>
      <p className="meta">
        <span>{things(s)} left</span>
        {s.area && <span><Icon n="pin" />{s.area}</span>}
      </p>
      <div className="tags">
        <span className="tag hot">Pickup {dayOf(s.pickup_day)}</span>
        {off > 0 && <span className="tag">{naira(off)} less than one by one</span>}
      </div>
      {s.note?.trim() && <section><p className="desc">{s.note.trim()}</p></section>}
      <Who label="Is moving out" p={{ full_name: s.name, avatar_url: s.photo, is_verified: s.verified }} shop={s.user_id} />
      <OpenInApp path={`/sale/${s.id}`} label="Take everything, or just one" note="See things before you pay." />
    </Post>
  );
}
