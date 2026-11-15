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

DART_DEFINES=""
[ -n "$MAPBOX_TOKEN" ] && DART_DEFINES="$DART_DEFINES --dart-define=MAPBOX_TOKEN=$MAPBOX_TOKEN"
[ -n "$SUPABASE_URL" ] && DART_DEFINES="$DART_DEFINES --dart-define=SUPABASE_URL=$SUPABASE_URL"
[ -n "$SUPABASE_ANON_KEY" ] && DART_DEFINES="$DART_DEFINES --dart-define=SUPABASE_ANON_KEY=$SUPABASE_ANON_KEY"
[ -n "$PAYSTACK_PUBLIC_KEY" ] && DART_DEFINES="$DART_DEFINES --dart-define=PAYSTACK_PUBLIC_KEY=$PAYSTACK_PUBLIC_KEY"
[ -n "$CLOUDINARY_CLOUD_NAME" ] && DART_DEFINES="$DART_DEFINES --dart-define=CLOUDINARY_CLOUD_NAME=$CLOUDINARY_CLOUD_NAME"
[ -n "$CLOUDINARY_API_KEY" ] && DART_DEFINES="$DART_DEFINES --dart-define=CLOUDINARY_API_KEY=$CLOUDINARY_API_KEY"
[ -n "$CLOUDINARY_UPLOAD_PRESET" ] && DART_DEFINES="$DART_DEFINES --dart-define=CLOUDINARY_UPLOAD_PRESET=$CLOUDINARY_UPLOAD_PRESET"
[ -n "$RESEND_API_KEY" ] && DART_DEFINES="$DART_DEFINES --dart-define=RESEND_API_KEY=$RESEND_API_KEY"
[ -n "$TERMII_API_KEY" ] && DART_DEFINES="$DART_DEFINES --dart-define=TERMII_API_KEY=$TERMII_API_KEY"
[ -n "$WEB_APP_URL" ] && DART_DEFINES="$DART_DEFINES --dart-define=WEB_APP_URL=$WEB_APP_URL"

echo "=== Building Flutter Student App (Web Release) ==="
flutter build web \
  -t lib/main.dart \
  --release \
  --tree-shake-icons \
  --no-wasm-dry-run \
  --base-href "/" \
  $DART_DEFINES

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
# 1. Root / receives Student App (served at app.plazapro.shop)
cp -r build/staging_student/* build/web/
# Explicitly preserve .well-known for Android App Links verification
if [ -d "web/.well-known" ]; then
  cp -r web/.well-known build/web/
fi

# 2. Subdirectory /admin receives Admin Console (served at admin.plazapro.shop)
mkdir -p build/web/admin
cp -r build/staging_admin/* build/web/admin/

# 3. Subdirectory /landing receives Landing Site (served at plazapro.shop)
mkdir -p build/web/landing
cp -r landing/* build/web/landing/

# 4. Generate high-priority unified single-page app redirects
cat << 'EOF' > build/web/_redirects
/admin/*  /admin/index.html  200
/*        /index.html        200
EOF

# Clean up temporary staging directories
rm -rf build/staging_student build/staging_admin

echo "=== Build Complete Successfully ==="
