import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { ogImage, clip, getHousing, naira, period } from "@/lib/data";
import { Gallery, Gone, OpenInApp, Who } from "@/app/ui";

type P = { params: Promise<{ id: string }> };
export const revalidate = 300;

export async function generateMetadata({ params }: P): Promise<Metadata> {
  const l = await getHousing((await params).id);
  if (!l) return { title: "Lodge not found" };
  const title = `${l.title} · ${naira(l.rent_amount)} ${period(l.rent_period)}`.trim();
  const description = clip(`${l.location || l.address || "Near FULAFIA"}. ${l.description ?? ""}`);
  return { title, description, alternates: { canonical: `/housing/${l.id}` }, openGraph: { title, description, url: `/housing/${l.id}`, images: ogImage(l.photos?.[0], `/og?t=${encodeURIComponent(title)}`) } };
}

export default async function Page({ params }: P) {
  const l = await getHousing((await params).id);
  if (!l) notFound();
  if (l.status !== "active") return <Gone what="lodge" status={l.status} />;
  const where = l.location || l.address;
  return (
    <main>
      <Gallery photos={l.photos ?? []} alt={l.title} />
      <h1>{l.title}</h1>
      <div className="price">{naira(l.rent_amount)} <small>{period(l.rent_period)}</small></div>
      <p className="meta">
        {where && <span>📍 {where}</span>}
        {l.room_type && <span>{l.room_type}</span>}
        {l.lodge_name && <span>{l.lodge_name}</span>}
      </p>
      <div className="tags">
        {l.is_verified && <span className="tag ok">✓ Verified listing</span>}
        {(l.amenities ?? []).slice(0, 10).map((a) => <span key={a} className="tag">{a}</span>)}
      </div>
      {l.description && <div className="card"><h2>About this place</h2><p className="desc">{l.description}</p></div>}
      <Who label="Landlord / agent" p={l.owner} />
      <OpenInApp path={`/housing/${l.id}`} label="View & message in Plaza" />
    </main>
  );
}
