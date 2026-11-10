#!/bin/bash
set -e

echo "=== Cleaning and Initializing Build Directory ==="
rm -rf build/web

echo "=== Checking Flutter SDK ==="
if [ ! -d "flutter" ]; then
  git clone https://github.com/flutter/flutter.git --depth 1 -b stable flutter
fi

export PATH="$PATH:$(pwd)/flutter/bin"

echo "=== Installing Dependencies ==="
flutter pub get

echo "=== Building Flutter Student App (Web Release) ==="
flutter build web \
  -t lib/main.dart \
  --release \
  --no-wasm-dry-run \
  --base-href "/"

echo "=== Building Standalone Admin Web Console ==="
# Temporarily swap web/ → web_admin/ so flutter uses the admin index.html
mv web web_student_tmp
cp -r web_admin web
flutter build web \
  -t lib/main_admin.dart \
  --release \
  --no-wasm-dry-run \
  --base-href "/" \
  -o build/web/admin || {
    echo "⚠️ Admin build fallback"
    mkdir -p build/web/admin
    cp -r web_admin/* build/web/admin/
}
# Restore student web/
rm -rf web
mv web_student_tmp web

echo "=== Copying Landing Site to Subdirectory ==="
mkdir -p build/web/landing
cp -r landing/* build/web/landing/

echo "=== Build Complete Successfully ==="
