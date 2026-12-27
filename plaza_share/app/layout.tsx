import type { Metadata, Viewport } from "next";
import localFont from "next/font/local";
import "./globals.css";
import { APP_URL, SITE_URL } from "@/lib/data";

const sans = localFont({ src: [{ path: "./fonts/DMSans-Regular.woff2", weight: "400" }, { path: "./fonts/DMSans-Medium.woff2", weight: "500 700" }], variable: "--font-sans", display: "swap" });
const sign = localFont({ src: "./fonts/Rowdies-Bold.woff2", weight: "700", variable: "--font-sign", display: "swap" });

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: { default: "Plaza: rooms, roommates and deals around campus", template: "%s · Plaza" },
  description: "Lodges, market, roommates and events around campus, for students and everyone nearby.",
  openGraph: { siteName: "Plaza", type: "website", locale: "en_NG" },
  twitter: { card: "summary_large_image" },
};
export const viewport: Viewport = {
  themeColor: [{ media: "(prefers-color-scheme: light)", color: "#faf8f3" }, { media: "(prefers-color-scheme: dark)", color: "#0c0b0a" }],
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${sans.variable} ${sign.variable}`}>
      <body>
        <header className="top"><div className="wrap">
          {/* eslint-disable-next-line @next/next/no-img-element */}
          <a className="logo" href={APP_URL}><img src="/logo.webp" width="30" height="30" alt="" />Plaza</a>
          <a className="btn small" href={APP_URL}>Open Plaza</a>
        </div></header>
        <div className="wrap">
          {children}
          <footer>Plaza by BT-LINKS CYBER VENTURES</footer>
        </div>
      </body>
    </html>
  );
}
