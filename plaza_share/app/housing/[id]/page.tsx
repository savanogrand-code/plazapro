import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { ogImage, clip, campusName, getHousing, naira, period, dayOf, listed, others, plain, takeoverDays, tour } from "@/lib/data";
import { Gone, Icon, More, OpenInApp, Post, Tour, Who } from "@/app/ui";

type P = { params: Promise<{ id: string }> };
export const revalidate = 300;
// None ahead of time: each page is kept from its first visit on
export const generateStaticParams = () => [];

export async function generateMetadata({ params }: P): Promise<Metadata> {
  const l = await getHousing((await params).id);
  if (!l) return { title: "Lodge not found" };
  // "Clean self-con in Gandu, near FULAFIA · ₦150,000 / year": what people type when they look for a room
  const area = clip((l.location || l.address || "").split(",")[0], 30), near = await campusName(l.campus_id), says = (w: string) => l.title.toLowerCase().includes(w.toLowerCase());
  const place = [area && !says(area) && `in ${area}`, near && !says(near) && !area.toLowerCase().includes(near.toLowerCase()) && `near ${near}`].filter(Boolean).join(", ");
  const title = `${[l.title.trim(), place].filter(Boolean).join(" ")} · ${naira(l.rent_amount)} ${period(l.rent_period)}`.trim();
  const description = clip(`${l.location || l.address || "Near campus"}. ${l.description ?? ""}`);
  return { title, description, robots: listed(l.status === "active"), alternates: { canonical: `/housing/${l.id}` }, openGraph: { title, description, url: `/housing/${l.id}`, images: ogImage(l.photos?.[0], `/og?t=${encodeURIComponent(title)}`) } };
}

export default async function Page({ params }: P) {
  const l = await getHousing((await params).id);
  if (!l) notFound();
  if (l.status !== "active") return <Gone what="lodge" status={l.status} />;
  const where = l.location || l.address, more = await others("housing", l), left = l.rent_period === "takeover" ? await takeoverDays(l.id) : null;
  return (
    <Post photos={l.photos ?? []} alt={l.title} after={<More title="More places near here" posts={more} />}>
      <p className="price">{naira(l.rent_amount)} <small>{period(l.rent_period)}</small></p>
      <h1>{l.title}</h1>
      <p className="meta">
        {where && <span><Icon n="pin" />{where}</span>}
        {l.lodge_name && <span>{l.lodge_name}</span>}
      </p>
      <div className="tags">
        {left && <span className="tag hot">Take over this room until {dayOf(left.until)}</span>}
        {l.is_verified && <span className="tag ok"><Icon n="check" />Verified place</span>}
        {(l.room_type || l.category) && <span className="tag hot">{plain(l.room_type || l.category)}</span>}
        {(l.amenities ?? []).slice(0, 10).map((a) => <span key={a} className="tag">{plain(a)}</span>)}
      </div>
      <Tour video={tour(l.video_url)} />
      {l.description?.trim() && <section><h2>About this place</h2><p className="desc">{l.description.trim()}</p></section>}
      <Who label={left ? "Is leaving this room" : "Landlord or agent"} p={l.owner} shop={l.owner_id} />
      <OpenInApp path={`/housing/${l.id}`} label={left ? "Message them" : "Message the owner"} note="See it in person before you pay." />
    </Post>
  );
}
