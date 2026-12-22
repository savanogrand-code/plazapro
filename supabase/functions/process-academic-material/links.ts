// Links to stored files. No imports, so it can be tested outside Deno.

/**
 * A link people can open. SUPABASE_URL can't be used for this: inside the server's
 * containers it is an internal address (http://api-gw:8000).
 */
export const publicFileUrl = (bucket: string, path: string, publicUrl?: string) =>
  `${(publicUrl || "https://api.plazapro.shop").replace(/\/+$/, "")}/storage/v1/object/public/${bucket}/${path}`;
