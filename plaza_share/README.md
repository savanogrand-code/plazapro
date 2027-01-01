# Plaza share pages (Next.js)

Fast public pages for shared links. They load in under a second on mobile data,
show rich previews on WhatsApp, X and Facebook, are indexable by Google, and have
an "Open in Plaza" button. Data comes from the same self-hosted Supabase via the
**anon key**, so RLS decides what is public. Only safe columns are selected:
never phone numbers or emails.

| Path | Shows |
|---|---|
| `/housing/{id}` | Lodge: photos, rent, location, amenities, landlord name and verification |
| `/market/{id}` | Item: photos, price, condition, seller name and verification |
| `/sale/{id}` | Moving out sale: everything in one room, pickup day, price for all of it |
| `/events/{id}` | Event: banner, date, venue, price, spots left |
| `/services/{id}` | Service: photos, prices, area, provider name |
| `/food/{id}` | Approved kitchen: photo, what it cooks, delivery fee |
| `/study/{id}` | Approved paper: course, session, the first questions |
| `/shop/{name or id}` | Someone's shop: name, badge, rating and everything they list. Never their number |
| `/og?t=…` | Branded fallback preview image |

Paths match the Flutter app's routes, so "Open in Plaza" goes to `APP_URL` + the same path.
Rented, sold, delisted and pending items show a friendly "not available" page.
Pages are cached for 5 minutes.

## Run

```bash
cp .env.example .env   # fill in SUPABASE_ANON_KEY
npm install && npm run dev   # http://localhost:3000
```

## Deploy (Contabo)

`go.plazapro.shop` reaches the server through a Cloudflare tunnel. Its port (3105) is set in the Cloudflare dashboard, not in nginx.

```bash
docker build -t plaza-share .
docker run -d --name plaza-share --restart unless-stopped -p 127.0.0.1:3105:3100 --env-file .env plaza-share
```

Then point DNS `go.plazapro.shop` at the server and use `nginx.conf.example` plus certbot.

The Flutter app's share buttons use `SHARE_URL` (default `https://go.plazapro.shop`).
