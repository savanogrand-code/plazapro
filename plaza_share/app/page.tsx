import { APP_URL } from "@/lib/data";
export default function Home() {
  return (
    <main className="gone">
      <h1>Wetin you dey find?</h1>
      <p>Rooms, roommates, phones, clothes and more, from people around your campus.</p>
      <a className="btn main" href={APP_URL}>Open Plaza</a>
    </main>
  );
}
