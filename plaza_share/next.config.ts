import type { NextConfig } from "next";
const config: NextConfig = {
  output: "standalone", // small Docker/PM2 deploy on the Contabo server
  images: { remotePatterns: [{ protocol: "https", hostname: "res.cloudinary.com" }, { protocol: "https", hostname: "api.plazapro.shop" }] },
  poweredByHeader: false,
};
export default config;
