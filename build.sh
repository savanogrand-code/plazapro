#!/bin/bash
set -e

echo "=== Checking Flutter SDK ==="
if [ ! -d "flutter" ]; then
  git clone https://github.com/flutter/flutter.git --depth 1 -b stable flutter
fi

export PATH="$PATH:$(pwd)/flutter/bin"

echo "=== Installing Dependencies ==="
flutter pub get

echo "=== Cleaning previous build directory ==="
rm -rf build/web build/temp_flutter_web build/temp_app build/app_dist

echo "=== Building Flutter Web Release ==="
flutter build web --release --no-wasm-dry-run --base-href "/"

echo "=== Preparing Separated Subdomain Trees ==="
mv build/web build/temp_flutter_web
mkdir -p build/web/app build/web/landing
cp -r landing/* build/web/landing/
mv build/temp_flutter_web/* build/web/app/
rm -rf build/temp_flutter_web
rm -f build/web/index.html

echo "=== Hybrid Build Complete ==="
