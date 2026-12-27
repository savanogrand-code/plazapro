import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { ogImage, clip, eventWhen, getEvent, naira, listed, plain } from "@/lib/data";
import { Gone, Icon, OpenInApp, Post, Who } from "@/app/ui";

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
    <Post photos={e.banner_url ? [e.banner_url] : []} alt={e.title}>
      <p className="price">{e.is_free ? "Free" : <>{naira(e.regular_price)} <small>a ticket</small></>}</p>
      <h1>{e.title}</h1>
      <p className="meta">
        <span><Icon n="date" />{eventWhen(e.event_date, e.time_string)}</span>
        {e.venue && <span><Icon n="pin" />{e.venue}</span>}
      </p>
      <div className="tags">
        {past && <span className="tag hot">This event has ended</span>}
        {left !== null && !past && <span className="tag hot">{left === 0 ? "Sold out" : left === 1 ? "1 spot left" : `${left} spots left`}</span>}
        {!e.is_free && (e.vip_price ?? 0) > 0 && <span className="tag">VIP {naira(e.vip_price)}</span>}
        {e.category && <span className="tag">{plain(e.category)}</span>}
      </div>
      {e.description?.trim() && <section><h2>About</h2><p className="desc">{e.description.trim()}</p></section>}
      <Who label="Organizer" p={{ full_name: e.organizer_name, avatar_url: null, is_verified: e.is_organizer_verified }} fallback="Organizer" />
      {!past && <OpenInApp path={`/events/${e.id}`} label={e.is_free ? "Save my spot" : "Get a ticket"} />}
    </Post>
  );
}
