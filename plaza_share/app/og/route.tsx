import { ImageResponse } from "next/og";

// Branded fallback share card: /og?t=Title
export async function GET(req: Request) {
  const t = (new URL(req.url).searchParams.get("t") ?? "Plaza").slice(0, 90);
  return new ImageResponse(
    (
      <div style={{ width: "100%", height: "100%", display: "flex", flexDirection: "column", justifyContent: "space-between",
                    background: "#faf8f3", padding: 72, fontFamily: "sans-serif", borderBottom: "24px solid #b86b00" }}>
        <div style={{ fontSize: 44, color: "#1c1917", display: "flex" }}>Plaza</div>
        <div style={{ fontSize: 68, color: "#1c1917", lineHeight: 1.1, display: "flex" }}>{t}</div>
        <div style={{ fontSize: 28, color: "#8A5000", fontFamily: "sans-serif", display: "flex" }}>Wetin you dey find?</div>
      </div>
    ),
    { width: 1200, height: 630, headers: { "Cache-Control": "public, max-age=86400" } },
  );
}
