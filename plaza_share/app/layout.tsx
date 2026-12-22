import type { Metadata, Viewport } from "next";
import { DM_Sans, Instrument_Serif } from "next/font/google";
import "./globals.css";
import { SITE_URL } from "@/lib/data";

const sans = DM_Sans({ subsets: ["latin"], variable: "--font-sans", display: "swap" });
const serif = Instrument_Serif({ subsets: ["latin"], weight: "400", variable: "--font-serif", display: "swap" });

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: { default: "Plaza · Campus life at FULAFIA", template: "%s · Plaza" },
  description: "Lodges, campus marketplace, roommates and events for FULAFIA students.",
  openGraph: { siteName: "Plaza", type: "website", locale: "en_NG" },
  twitter: { card: "summary_large_image" },
};
export const viewport: Viewport = {
  themeColor: [{ media: "(prefers-color-scheme: light)", color: "#FAF8F3" }, { media: "(prefers-color-scheme: dark)", color: "#15130F" }],
};

export default function RootLayout({ children }: { children: React.ReactNode }) {
  return (
    <html lang="en" className={`${sans.variable} ${serif.variable}`}>
      <body>
        <div className="wrap">
          <header className="top">
            <a className="brand" href="/">Plaza<span>.</span></a>
          </header>
          {children}
          <footer>Plaza by BT-LINKS CYBER VENTURES · Federal University of Lafia</footer>
        </div>
      </body>
    </html>
  );
}
