import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { ogImage, clip, getItem, naira, listed } from "@/lib/data";
import { Gallery, Gone, OpenInApp, Who } from "@/app/ui";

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
  return (
    <main>
      <Gallery photos={i.photos ?? []} alt={i.title} />
      <h1>{i.title}</h1>
      <div className="price">{naira(i.price)}</div>
      <p className="meta">
        {i.location_text && <span>📍 {i.location_text}</span>}
        {i.category && <span>{i.category}</span>}
      </p>
      <div className="tags">{cond(i.condition) && <span className="tag hot">{cond(i.condition)}</span>}</div>
      {i.description && <div className="card"><h2>Details</h2><p className="desc">{i.description}</p></div>}
      <Who label="Seller" p={i.seller} shop={i.seller_id} />
      <OpenInApp path={`/market/${i.id}`} label="Message seller in Plaza" />
    </main>
  );
}
