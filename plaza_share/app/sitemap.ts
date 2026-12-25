import type { MetadataRoute } from "next";
import { SITE_URL, livePosts } from "@/lib/data";

// Made when someone asks, not while building: the build machine has no key.
export const dynamic = "force-dynamic";

export default async function sitemap(): Promise<MetadataRoute.Sitemap> {
  return (await livePosts()).map((p) => ({ url: `${SITE_URL}${p.path}`, lastModified: p.changed ?? undefined }));
}
