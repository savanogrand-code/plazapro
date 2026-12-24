import type { NextConfig } from "next";
const config: NextConfig = {
  output: "standalone", // small Docker/PM2 deploy on the Contabo server
  images: { remotePatterns: [{ protocol: "https", hostname: "res.cloudinary.com" }, { protocol: "https", hostname: "api.plazapro.shop" }] },
  poweredByHeader: false,
  expireTime: 3600, // a kept page is never older than an hour, so a removed post doesn't come back
  experimental: { isrFlushToDisk: false }, // pages are kept in memory only: made-up links can't fill the disk
};
export default config;
