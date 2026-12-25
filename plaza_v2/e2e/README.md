# Browser tests

They open the built web app in a real browser, against a pretend server (`kit.js`). Nothing reaches the live one.

```
cd plaza_v2
flutter build web --release --no-wasm-dry-run --no-web-resources-cdn \
  --dart-define=SUPABASE_URL=https://api.plazapro.shop --dart-define=SUPABASE_ANON_KEY=test-key --dart-define=LITE=false
cd e2e && npm ci && npx playwright install chromium   # skip the last one if a browser is already there
node run.js                 # everything, at 390 px
W=320 node run.js offer     # one test, on a small phone
```

Pictures of each step land in `e2e/shots/`. Add a test in `specs.js`. GitHub runs them on every change (`.github/workflows/browser-tests.yml`).
