#!/usr/bin/env bash
# Runs the real paystack-checkout code with a stand-in database and Paystack. Needs Node 22+. Touches nothing live, moves no money.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
cp "$here/../../../../supabase/functions/paystack-checkout/index.ts" "$here/test.ts" "$tmp/"
sed -i -e 's#^import { serve }.*#const serve = (h: any) => { (globalThis as any).handler = h; };#' \
  -e 's#^import { createClient, type SupabaseClient }.*#type SupabaseClient = any; const createClient = (globalThis as any).createClient;#' "$tmp/index.ts"
cd "$tmp"; echo '{"type":"module"}' > package.json
node --experimental-strip-types --no-warnings test.ts
