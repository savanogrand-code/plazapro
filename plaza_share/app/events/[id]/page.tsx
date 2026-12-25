import type { Metadata } from "next";
import Image from "next/image";
import { notFound } from "next/navigation";
import { ogImage, clip, eventWhen, getEvent, img, naira, listed } from "@/lib/data";
import { Gone, OpenInApp } from "@/app/ui";

type P = { params: Promise<{ id: string }> };
export const revalidate = 300;
// None ahead of time: each page is kept from its first visit on
export const generateStaticParams = () => [];

export async function generateMetadata({ params }: P): Promise<Metadata> {
  const e = await getEvent((await params).id);
  if (!e) return { title: "Event not found" };
  const title = e.title;
  const description = clip(`${eventWhen(e.event_date, e.time_string)}${e.venue ? " · " + e.venue : ""}. ${e.is_free ? "Free RSVP." : "Tickets from " + naira(e.regular_price) + "."} ${e.description ?? ""}`);
  return { title, description, robots: listed(!e.status || e.status === "active"), alternates: { canonical: `/events/${e.id}` }, openGraph: { title, description, url: `/events/${e.id}`, images: ogImage(e.banner_url, `/og?t=${encodeURIComponent(title)}`) } };
}

export default async function Page({ params }: P) {
  const e = await getEvent((await params).id);
  if (!e) notFound();
  if (e.status && e.status !== "active") return <Gone what="event" status={e.status} />;
  const past = new Date(e.event_date).getTime() < Date.now() - 6 * 3600e3;
  const left = e.capacity ? Math.max(0, e.capacity - (e.attendees_count ?? 0)) : null;
  return (
    <main>
      <div className="hero">{e.banner_url && <Image unoptimized src={img(e.banner_url, 800)!} alt={e.title} fill priority sizes="(max-width: 720px) 100vw, 720px" />}</div>
      <h1>{e.title}</h1>
      <p className="meta" style={{ fontSize: 17 }}>
        <span>🗓 {eventWhen(e.event_date, e.time_string)}</span>
        {e.venue && <span>📍 {e.venue}</span>}
      </p>
      <div className="tags">
        <span className="tag hot">{e.is_free ? "Free" : `From ${naira(e.regular_price)}`}</span>
        {!e.is_free && (e.vip_price ?? 0) > 0 && <span className="tag">VIP {naira(e.vip_price)}</span>}
        {e.category && <span className="tag">{e.category}</span>}
        {left !== null && !past && <span className="tag">{left === 0 ? "Sold out" : `${left} spots left`}</span>}
        {past && <span className="tag">This event has ended</span>}
      </div>
      {e.description && <div className="card"><h2>About</h2><p className="desc">{e.description}</p></div>}
      <div className="card who">
        <div className="avatar">{(e.organizer_name ?? "P")[0]}</div>
        <div>
          <div style={{ fontWeight: 700 }}>{e.organizer_name ?? "Organizer"}{e.is_organizer_verified ? " ✓" : ""}</div>
          <div style={{ color: "var(--muted)", fontSize: 14 }}>Organizer</div>
        </div>
      </div>
      {!past && <OpenInApp path={`/events/${e.id}`} label={e.is_free ? "RSVP in Plaza" : "Get tickets in Plaza"} />}
    </main>
  );
}
