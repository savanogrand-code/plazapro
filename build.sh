#!/bin/bash
set -e

echo "=== Installing Flutter SDK on Vercel ==="
if [ ! -d "flutter" ]; then
  git clone https://github.com/flutter/flutter.git --depth 1 -b stable flutter
fi

export PATH="$PATH:$(pwd)/flutter/bin"

echo "=== Installing Dependencies ==="
flutter pub get

echo "=== Building Flutter Web Release ==="
flutter build web --release --no-wasm-dry-run --base-href "/app/"

echo "=== Preparing Hybrid Output (Landing Page + Web App) ==="
mkdir -p build/temp_app
mv build/web/* build/temp_app/ 2>/dev/null || true
mkdir -p build/web/app
mv build/temp_app/* build/web/app/ 2>/dev/null || true
rm -rf build/temp_app

echo "=== Copying Standalone Landing Page to Root ==="
cp -r landing/* build/web/

echo "=== Build Complete ==="