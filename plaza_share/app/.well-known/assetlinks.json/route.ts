// Lets go.plazapro.shop links open straight in the Android app.
// The fingerprint isn't secret. See plaza_v2/android/SIGNING.md.
export const dynamic = "force-dynamic"; // read the setting when asked, not when built

export function GET() {
  const print = process.env.ANDROID_CERT_SHA256 || "2A:0A:1F:00:F4:42:7C:BA:BC:CA:AF:9A:1F:A7:8A:7B:61:72:53:B5:E8:15:06:B3:6F:97:CB:AD:63:F2:22:48";
  return Response.json([
    {
      relation: ["delegate_permission/common.handle_all_urls"],
      target: { namespace: "android_app", package_name: "shop.plazapro.plaza", sha256_cert_fingerprints: [print] },
    },
  ]);
}
