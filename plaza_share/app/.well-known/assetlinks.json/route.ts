// Lets go.plazapro.shop links open straight in the Android app.
// The fingerprint isn't secret. See plaza_v2/android/SIGNING.md.
export const dynamic = "force-dynamic"; // read the setting when asked, not when built

export function GET() {
  const print = process.env.ANDROID_CERT_SHA256;
  if (!print) return new Response("Not set up yet", { status: 404 });
  return Response.json([
    {
      relation: ["delegate_permission/common.handle_all_urls"],
      target: { namespace: "android_app", package_name: "shop.plazapro.plaza", sha256_cert_fingerprints: [print] },
    },
  ]);
}
