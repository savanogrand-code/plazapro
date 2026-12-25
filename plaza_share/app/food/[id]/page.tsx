import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { clip, getKitchen, naira, ogImage } from "@/lib/data";
import { Gallery, Gone, OpenInApp } from "@/app/ui";

type P = { params: Promise<{ id: string }> };
export const revalidate = 300;
// None ahead of time: each page is kept from its first visit on
export const generateStaticParams = () => [];

export async function generateMetadata({ params }: P): Promise<Metadata> {
  const k = await getKitchen((await params).id);
  if (!k || k.status !== "active") return { title: "Kitchen not found" };
  const description = clip([k.specialty, k.lodge_name, k.bio].filter(Boolean).join(". "));
  return { title: k.name, description, alternates: { canonical: `/food/${k.id}` }, openGraph: { title: k.name, description, url: `/food/${k.id}`, images: ogImage(k.avatar_url, `/og?t=${encodeURIComponent(k.name)}`) } };
}

export default async function Page({ params }: P) {
  const k = await getKitchen((await params).id);
  if (!k) notFound();
  if (k.status !== "active") return <Gone what="kitchen" />;
  return (
    <main>
      {k.avatar_url && <Gallery photos={[k.avatar_url]} alt={k.name} />}
      <h1>{k.name}</h1>
      <p className="meta">{k.specialty && <span>{k.specialty}</span>}{k.lodge_name && <span>📍 {k.lodge_name}</span>}</p>
      <div className="tags">
        <span className="tag hot">{k.delivery_fee ? `Delivery ${naira(k.delivery_fee)}` : "Free delivery"}</span>
        {k.is_open_now === false && <span className="tag">Closed now</span>}
      </div>
      {k.bio && <div className="card"><h2>About</h2><p className="desc">{k.bio}</p></div>}
      <OpenInApp path={`/food/${k.id}`} label="See the menu in Plaza" />
    </main>
  );
}
