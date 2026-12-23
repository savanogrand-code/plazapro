#!/usr/bin/env bash
# Shows how well the AI reads four made-up exam photos: clear, blurry, two pages, and one with a drawing and a table.
#   GEMINI_API_KEY (and GEMINI_MODEL) from the environment, OUT=folder for the papers it makes.
# Each photo is read 3 times (TIMES=1 for a quick look). Fails when a number or formula is wrong and not marked, or a drawing is cut off.
# Needs Node 22+ and npm. The database and storage are stand-ins, so it touches nothing live. It never prints the key.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
src="$here/../../../../supabase/functions/process-academic-material"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
cp "$src"/*.ts "$here/real_ai.ts" "$tmp/"
export PHOTOS="$here/photos" OUT="$(realpath -m "${OUT:-./papers}")"
sed -i -e 's#^import { serve }.*#const serve = (h: any) => { (globalThis as any).handler = h; };#' \
  -e 's#^import { createClient }.*#const createClient = (globalThis as any).createClient;#' \
  -e 's#https://esm.sh/pdf-lib#pdf-lib#' -e 's#https://esm.sh/jpeg-js@0.4.4#jpeg-js#' -e 's#https://esm.sh/@pdf-lib/fontkit@1.1.1#@pdf-lib/fontkit#' "$tmp/index.ts"
cd "$tmp"; npm init -y >/dev/null; npm install --silent --no-audit --no-fund pdf-lib@1.17.1 @pdf-lib/fontkit@1.1.1 jpeg-js@0.4.4 >/dev/null
node --experimental-strip-types --no-warnings real_ai.ts
