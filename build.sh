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
rm -rf build/web

echo "=== Building Flutter Web Release ==="
flutter build web --release --no-wasm-dry-run --base-href "/"

echo "=== Copying Landing Site to Subdirectory ==="
mkdir -p build/web/landing
cp -r landing/* build/web/landing/

echo "=== Build Complete ==="
