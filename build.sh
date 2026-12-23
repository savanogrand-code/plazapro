#!/bin/bash
set -e

# Trap directory swapping cleanup on unexpected exit or error
trap 'if [ -d "web_student_tmp" ]; then rm -rf web && mv web_student_tmp web; fi' EXIT ERR

echo "=== Cleaning and Initializing Build Directory ==="
rm -rf build/web

echo "=== Checking Flutter SDK ==="
if [ ! -d "flutter" ]; then
  git clone https://github.com/flutter/flutter.git --depth 1 -b stable flutter
fi

export PATH="$PATH:$(pwd)/flutter/bin"

echo "=== Installing Dependencies ==="
flutter pub get

echo "=== Configuring Build Environment Variables ==="
if [ -f .env ]; then
  while IFS='=' read -r key val || [ -n "$key" ]; do
    [[ "$key" =~ ^[[:space:]]*# ]] && continue
    [[ -z "$key" ]] && continue
    key=$(echo "$key" | tr -d '\r' | xargs)
    val=$(echo "$val" | tr -d '\r' | xargs)
    if [ -n "$key" ] && [ -z "${!key}" ]; then
      export "$key=$val"
    fi
  done < .env
fi

# Everything in the web build is public, so only a public Mapbox token may go in.
if [ -n "$MAPBOX_TOKEN" ] && [ "${MAPBOX_TOKEN#pk.}" = "$MAPBOX_TOKEN" ]; then
  echo "WARNING: MAPBOX_TOKEN is not a public token (pk.…). Leaving it out; maps will be off."
  unset MAPBOX_TOKEN
fi

DART_DEFINES=""
[ -n "$MAPBOX_TOKEN" ] && DART_DEFINES="$DART_DEFINES --dart-define=MAPBOX_TOKEN=$MAPBOX_TOKEN"
[ -n "$SUPABASE_URL" ] && DART_DEFINES="$DART_DEFINES --dart-define=SUPABASE_URL=$SUPABASE_URL"
[ -n "$SUPABASE_ANON_KEY" ] && DART_DEFINES="$DART_DEFINES --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY"
[ -n "$PAYSTACK_PUBLIC_KEY" ] && DART_DEFINES="$DART_DEFINES --dart-define=PAYSTACK_PUBLIC_KEY=$PAYSTACK_PUBLIC_KEY"
[ -n "$CLOUDINARY_CLOUD_NAME" ] && DART_DEFINES="$DART_DEFINES --dart-define=CLOUDINARY_CLOUD_NAME=$CLOUDINARY_CLOUD_NAME"
[ -n "$CLOUDINARY_API_KEY" ] && DART_DEFINES="$DART_DEFINES --dart-define=CLOUDINARY_API_KEY=$CLOUDINARY_API_KEY"
[ -n "$CLOUDINARY_UPLOAD_PRESET" ] && DART_DEFINES="$DART_DEFINES --dart-define=CLOUDINARY_UPLOAD_PRESET=$CLOUDINARY_UPLOAD_PRESET"
# RESEND_API_KEY and TERMII_API_KEY are server-only secrets (send-email / send-sms
# edge functions). Never pass them as --dart-define: that embeds them in the web bundle.
[ -n "$WEB_APP_URL" ] && DART_DEFINES="$DART_DEFINES --dart-define=WEB_APP_URL=$WEB_APP_URL"

echo "=== Building Plaza v2 lite web (student app) ==="
# plaza_v2 has no built-in key. If the host doesn't set one, use the public (anon)
# key the first app already ships with; without any, stop instead of shipping a blank app.
if [ -z "$SUPABASE_ANON_KEY" ]; then
  SUPABASE_ANON_KEY="$(grep -A3 "'SUPABASE_ANON_KEY'" lib/core/constants/app_constants.dart | grep -oE "eyJ[A-Za-z0-9_.-]+|sb_publishable_[A-Za-z0-9_-]+" | head -1)"
  DART_DEFINES="$DART_DEFINES --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY"
fi
[ -n "$SUPABASE_ANON_KEY" ] || { echo "SUPABASE_ANON_KEY is not set"; exit 1; }
(
  cd plaza_v2
  rm -rf build/web
  flutter build web --release --no-wasm-dry-run --no-web-resources-cdn --base-href "/" $DART_DEFINES
)
mkdir -p build/web
cp -r plaza_v2/build/web/. build/web/
# One folder per release: cached for good, and never mixed with another release
# (the first version of the app told browsers to keep /assets for a year).
RELEASE="$(git rev-parse --short=12 HEAD 2>/dev/null || date +%s)"
mkdir -p "build/web/b/$RELEASE"
mv build/web/assets build/web/canvaskit build/web/main.dart.js* "build/web/b/$RELEASE/"
sed -i "s#^const release = '';#const release = '/b/$RELEASE/';#" build/web/flutter_bootstrap.js
grep -q "const release = '/b/$RELEASE/';" build/web/flutter_bootstrap.js
rm -f "build/web/b/$RELEASE"/canvaskit/*.symbols "build/web/b/$RELEASE"/canvaskit/*/*.symbols

# Temporarily stage student app build output
mkdir -p build/staging_student
mv build/web/* build/staging_student/

echo "=== Building Standalone Admin Web Console ==="
# Temporarily swap web/ → web_admin/ so flutter uses the admin index.html
mv web web_student_tmp
cp -r web_admin web

flutter build web \
  -t lib/main_admin.dart \
  --release \
  --tree-shake-icons \
  --no-wasm-dry-run \
  --base-href "/admin/" \
  $DART_DEFINES

# Restore student web/
rm -rf web
mv web_student_tmp web

# Stage compiled admin console build output
mkdir -p build/staging_admin
mv build/web/* build/staging_admin/

echo "=== Assembling Unified Production Web Output ==="
# 1. Root / receives the Plaza v2 lite app (served at app.plazapro.shop)
cp -r build/staging_student/* build/web/
# Explicitly preserve .well-known for Android App Links verification
if [ -d "web/.well-known" ]; then
  cp -r web/.well-known build/web/
fi
# The signing key's fingerprint lets shared links open in the Android app.
# See plaza_v2/android/SIGNING.md.
ANDROID_CERT_SHA256="${ANDROID_CERT_SHA256:-2A:0A:1F:00:F4:42:7C:BA:BC:CA:AF:9A:1F:A7:8A:7B:61:72:53:B5:E8:15:06:B3:6F:97:CB:AD:63:F2:22:48}"
if [ -f build/web/.well-known/assetlinks.json ]; then
  sed -i "s/%%RELEASE_SHA256_FINGERPRINT%%/$ANDROID_CERT_SHA256/" build/web/.well-known/assetlinks.json
fi

# 2. Subdirectory /admin receives Admin Console (served at admin.plazapro.shop)
mkdir -p build/web/admin
cp -r build/staging_admin/* build/web/admin/

# 3. Subdirectory /landing receives Landing Site (served at plazapro.shop)
mkdir -p build/web/landing
cp -r landing/* build/web/landing/
# The public (anon) key, so the landing page can show real posts
sed -i "s|%%SUPABASE_ANON_KEY%%|$SUPABASE_ANON_KEY|" build/web/landing/index.html

# 4. Generate high-priority unified single-page app redirects
cat << 'EOF' > build/web/_redirects
/admin/*  /admin/index.html  200
/*        /index.html        200
EOF

# Vercel serves a real /index.html before looking at the host rules in vercel.json,
# which would hide the landing page. The app's page is therefore called app.html.
mv build/web/index.html build/web/app.html
sed -i 's#/index.html        200#/app.html        200#' build/web/_redirects

# Clean up temporary staging directories
rm -rf build/staging_student build/staging_admin

echo "=== Build Complete Successfully ==="
