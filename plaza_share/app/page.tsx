import { APP_URL } from "@/lib/data";
export default function Home() {
  return (
    <main className="gone">
      <h1>Campus life at FULAFIA, in one app</h1>
      <p className="meta" style={{ justifyContent: "center" }}>Verified lodges · Campus marketplace · Roommates · Events</p>
      <p style={{ marginTop: 24 }}><a className="btn" href={APP_URL}>Open Plaza</a></p>
    </main>
  );
}
