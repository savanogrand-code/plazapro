import type { Metadata } from "next";
import { notFound } from "next/navigation";
import { clip, getPaper, ogImage } from "@/lib/data";
import { Gone, OpenInApp } from "@/app/ui";

type P = { params: Promise<{ id: string }> };
export const revalidate = 300;
// None ahead of time: each page is kept from its first visit on
export const generateStaticParams = () => [];

const when = (p: { session_year: string | null; semester: string | null }) =>
  [p.session_year?.replace(" Session", ""), p.session_year?.includes("Semester") ? null : p.semester].filter(Boolean).join(", ");

export async function generateMetadata({ params }: P): Promise<Metadata> {
  const p = await getPaper((await params).id);
  if (!p?.is_verified) return { title: "Paper not found" };
  const title = `${p.course_code} · ${p.course_title}`;
  const description = clip([when(p), p.level, p.department].filter(Boolean).join(" · "));
  return { title, description, alternates: { canonical: `/study/${p.id}` }, openGraph: { title, description, url: `/study/${p.id}`, images: ogImage(null, `/og?t=${encodeURIComponent(title)}`) } };
}

export default async function Page({ params }: P) {
  const p = await getPaper((await params).id);
  if (!p) notFound();
  if (!p.is_verified) return <Gone what="paper" status="pending_approval" />;
  return (
    <main>
      <h1>{p.course_code}</h1>
      <p className="meta" style={{ fontSize: 17 }}><span>{p.course_title}</span></p>
      <div className="tags">{[when(p), p.level, p.department].filter(Boolean).map((t) => <span key={t} className="tag">{t}</span>)}</div>
      {p.content_text && <div className="card"><h2>First questions</h2><p className="desc">{clip(p.content_text, 420)}</p></div>}
      <OpenInApp path={`/study/${p.id}`} label="Read it all in Plaza" />
    </main>
  );
}
