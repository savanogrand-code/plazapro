#!/usr/bin/env bash
# Runs the real process-academic-material code with a stand-in database, storage and AI.
# Needs Node 22+ and npm. Touches nothing live.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
src="$here/../../../../supabase/functions/process-academic-material"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
cp "$src"/*.ts "$here/test.ts" "$tmp/"
export PHOTOS="$here/photos"
sed -i -e 's#^import { serve }.*#const serve = (h: any) => { (globalThis as any).handler = h; };#' \
  -e 's#^import { createClient }.*#const createClient = (globalThis as any).createClient;#' \
  -e 's#https://esm.sh/pdf-lib#pdf-lib#' -e 's#https://esm.sh/jpeg-js@0.4.4#jpeg-js#' -e 's#https://esm.sh/@pdf-lib/fontkit@1.1.1#@pdf-lib/fontkit#' "$tmp/index.ts"
cd "$tmp"; npm init -y >/dev/null; npm install --silent --no-audit --no-fund pdf-lib@1.17.1 @pdf-lib/fontkit@1.1.1 jpeg-js@0.4.4 >/dev/null
node --experimental-strip-types --no-warnings test.ts
