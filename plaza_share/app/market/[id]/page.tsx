import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { ogImage, clip, getItem, naira, listed, others, plain, tour } from "@/lib/data";
import { Gone, Icon, More, OpenInApp, Post, Tour, Who } from "@/app/ui";

type P = { params: Promise<{ id: string }> };
export const revalidate = 300;
// None ahead of time: each page is kept from its first visit on
export const generateStaticParams = () => [];

const cond = (c: string | null) => (c ? c.replace(/_/g, " ").replace(/^\w/, (s) => s.toUpperCase()) : null);

export async function generateMetadata({ params }: P): Promise<Metadata> {
  const i = await getItem((await params).id);
  if (!i) return { title: "Item not found" };
  const title = `${i.title} · ${naira(i.price)}`;
  const description = clip(`${cond(i.condition) ?? ""} ${i.location_text ? "· " + i.location_text : ""}. ${i.description ?? ""}`);
  return { title, description, robots: listed(i.status === "active"), alternates: { canonical: `/market/${i.id}` }, openGraph: { title, description, url: `/market/${i.id}`, images: ogImage(i.photos?.[0], `/og?t=${encodeURIComponent(title)}`) } };
}

export default async function Page({ params }: P) {
  const i = await getItem((await params).id);
  if (!i) notFound();
  if (i.status !== "active") return <Gone what="item" status={i.status} />;
  const more = await others("market", i);
  return (
    <Post photos={i.photos ?? []} alt={i.title} after={<More title="More to buy near here" posts={more} />}>
      <p className="price">{naira(i.price)}</p>
      <h1>{i.title}</h1>
      {i.location_text && <p className="meta"><span><Icon n="pin" />{i.location_text}</span></p>}
      <div className="tags">
        {cond(i.condition) && <span className="tag hot">{cond(i.condition)}</span>}
        {i.category && <span className="tag">{plain(i.category)}</span>}
      </div>
      <Tour video={tour(i.video_url)} />
      {i.description?.trim() && <section><h2>Details</h2><p className="desc">{i.description.trim()}</p></section>}
      <Who label="Seller" p={i.seller} shop={i.seller_id} />
      <OpenInApp path={`/market/${i.id}`} label="Message the seller" note="See it in person before you pay." />
    </Post>
  );
}
