import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { clip, getService, naira, ogImage, listed } from "@/lib/data";
import { Gallery, Gone, OpenInApp, Who } from "@/app/ui";

type P = { params: Promise<{ id: string }> };
export const revalidate = 300;
// None ahead of time: each page is kept from its first visit on
export const generateStaticParams = () => [];

export async function generateMetadata({ params }: P): Promise<Metadata> {
  const s = await getService((await params).id);
  if (!s) return { title: "Service not found" };
  const title = `${s.title} · from ${naira(s.starting_price)}`;
  const description = clip(`${s.location ? s.location + ". " : ""}${s.description ?? ""}`);
  return { title, description, robots: listed(s.status === "active"), alternates: { canonical: `/services/${s.id}` }, openGraph: { title, description, url: `/services/${s.id}`, images: ogImage(s.portfolio_photos?.[0], `/og?t=${encodeURIComponent(title)}`) } };
}

export default async function Page({ params }: P) {
  const s = await getService((await params).id);
  if (!s) notFound();
  if (s.status !== "active") return <Gone what="service" status={s.status} />;
  const prices = (s.packages ?? []).filter((p) => p.title);
  return (
    <main>
      {!!s.portfolio_photos?.length && <Gallery photos={s.portfolio_photos} alt={s.title} />}
      <h1>{s.title}</h1>
      <div className="price">From {naira(s.starting_price)}</div>
      {s.location && <p className="meta"><span>📍 {s.location}</span></p>}
      {s.description && <div className="card"><h2>Details</h2><p className="desc">{s.description}</p></div>}
      {prices.length > 0 && <div className="card"><h2>Prices</h2>{prices.map((p, i) => <p key={i}>{p.title}: {naira(p.price)}</p>)}</div>}
      <Who label="Offers this service" p={{ full_name: s.provider_name, avatar_url: s.provider_avatar, is_verified: s.is_provider_verified }} />
      <OpenInApp path={`/services/${s.id}`} label="Contact them in Plaza" />
    </main>
  );
}
