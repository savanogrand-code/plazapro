# Plaza v2

A from-scratch rebuild of the Plaza app, following ROADMAP.md. It runs against the same self-hosted Supabase backend (`api.plazapro.shop`) as v1 and uses the same tables, columns and storage buckets, so it needs **no database migrations**.

## Run
```bash
cd plaza_v2
flutter pub get
flutter run --dart-define-from-file=../.env      # needs SUPABASE_ANON_KEY
flutter build web --release --dart-define-from-file=../.env
```

## Structure
```
lib/
  core/
    config/env.dart            build-time config
    theme/tokens.dart          Verdant 2.0 colour, spacing, radius, motion tokens
    theme/theme.dart           light and dark ThemeData + PlazaColors extension
    data/models/               Profile, HousingListing, MarketItem, Conversation, Message
    data/repositories/         PlazaRepository (the only code that talks to Supabase)
    providers.dart             auth, profile, favourites (optimistic), theme mode
    router/router.dart         go_router with an auth guard and a 5-tab shell
    widgets/                   UI kit, ListingCard/Grid, shared ListingDetail
  features/
    auth/       welcome, sign in, sign up, password reset
    home/       greeting, quick actions, housing and market rails, safety card
    housing/    filtered feed (category, verified, search) + detail page
    marketplace/ filtered feed + detail page + mark as sold
    chat/       realtime inbox (profiles fetched in one batch) + thread with read receipts
    saved/      favourites, filterable by type
    profile/    stats, my listings, edit profile, settings (theme, sign out)
    create/     create sheet + one form for housing and marketplace listings, with photo upload
    verification/ student track (ID + selfie + matric) and host track (NIN + property proof)
```

## Design changes from v1 (Verdant 2.0)
- Same identity: cream and charcoal backgrounds, amber accent, Instrument Serif headings, DM Sans body text.
- `amberInk` (#8A5000) is used for amber *text*, so it passes WCAG AA contrast. v1's #B86B00 on cream fails for body text.
- One token set (`tokens.dart`) replaces v1's two overlapping theme systems (app_* and campus_*).
- Every screen has loading skeletons, empty states and error states with a retry button.
- The layout adapts to screen width: a bottom bar on phones, a navigation rail at 840px and wider, and a two-column detail page on desktop.

## Not built yet (next passes)
Phase 2: academics, push notifications, paid tickets (with Paystack), gatekeeper scanner.
Phase 3: Paystack, food and services, escrow.

## Verification and avatars
- Documents upload to the **private** `verification-docs` bucket, saved as `<uid>/<type>-<ts>.<ext>`. Only the object path goes into `user_kyc`, never a long-lived signed URL. Admin tools should create short-lived signed URLs when someone needs to view a document.
- The submission is upserted into `user_kyc` (`status = 'pending'`).
- The status shown in the app comes from `profiles.is_verified` / `verification_status` (set by admins) combined with the user's `user_kyc.status`.
- **Known server behaviour:** the `trg_protect_profile_roles` trigger stops non-admins from changing `profiles.verification_status`. v1 tried to set it to `pending` on submit, so v1 submissions threw an error after the KYC row was saved. v2 treats that profile update as best-effort and doesn't depend on it.
- Avatars upload to the public `avatars` bucket as `<uid>-<ts>.<ext>` (the same naming as v1), and `profiles.avatar_url` is updated.

## Images (Cloudinary `drjomxmbv`)
- **Upload:** listing photos are uploaded unsigned through the `plaza_listings` preset (the one v1 uses) into `plaza/marketplace` or `plaza/listings`. If Cloudinary fails, the photo goes to the Supabase `marketplace-photos` bucket instead. Override with `CLOUDINARY_CLOUD_NAME` / `CLOUDINARY_LISTING_PRESET`.
- **Delivery:** `NetImage` measures the space each image is drawn in. `optimizedImageUrl` then requests `f_auto,q_auto,c_limit,w_N` from Cloudinary, or `/storage/v1/render/image/...` from imgproxy for Supabase images. Widths are rounded up to 160px steps so nearby sizes reuse the same cached version, which keeps Cloudinary transformation counts low on the Free plan.

## Roommates and events
- **Roommates:** uses `roommate_requests` and `roommate_handshakes`. Each person has one active post (posting again closes the older one). The match score compares 6 lifestyle habits: an exact match scores full points, a flexible answer on either side scores 60%, and a clash scores 0. Gender preference isn't scored. When a handshake is accepted, both people see each other's phone number (as in v1).
- **Events:** uses `campus_events` (browse, create, banner upload via Cloudinary) and `event_tickets` (read only) to show a QR pass.
- **Free RSVP needs `supabase/claim_free_event_ticket.sql` applied on the server.** Since the 2026-11-15 hardening patch, the app can't create tickets directly, so free events had no way to issue one (v1's free booking fails for this reason). The function issues one ticket per user, for free events only, within capacity. Until it's applied, the app shows "Free RSVP isn't switched on yet".
- Paid tickets keep using the existing `paystack-checkout` function. The checkout screen in the app comes with the Phase 3 payments work.

## Map (Mapbox)
- Pass `MAPBOX_TOKEN` (already in `.env.example`). Tiles are Mapbox `light-v11` / `dark-v11`, switching with the app theme, drawn with `flutter_map`. The "© Mapbox © OpenStreetMap" credit is required by Mapbox's terms.
- `/housing/map`: price pins for every lodge that has coordinates, with a category filter. Tapping a pin shows a preview card with the distance from campus. Lodges without a pin are counted.
- The housing detail page shows a small map when coordinates exist. The "List a place" form has a pin picker that saves `latitude` / `longitude` (existing columns).
- The campus centre (8.506, 8.5227) comes from Mapbox geocoding.
- **For the production web build, use a URL-restricted token** (account.mapbox.com → Tokens → URL restrictions: `app.plazapro.shop`). The default public token works anywhere and bills your account.

## Payments (Paystack)

- `PaymentRepository` calls the `paystack-checkout` edge function (`initialize` / `verify`). Prices are set by the server, never by the app.
- `showCheckout` opens Paystack's hosted page, then confirms on app resume, every 6s for ~3 min, or when the user taps "I've paid".
- **Paid event tickets:** choose Regular or VIP, pay, then go straight to the QR pass.
- **Listing boosts:** owners pick 3, 7 or 14 days (₦500, ₦1,000 or ₦1,800). These tiers must match `BOOST_TIERS` in the function.
- **Server fixes in `supabase/functions/paystack-checkout`:** the function now requires a user JWT, takes event and boost prices from the server, validates events (active, not past, capacity), and no longer overwrites `event_id`/`listing_id` with undefined (this was why paid tickets and boosts were never fulfilled). **Redeploy the function** on the server for these to take effect.

## Notifications

- Run `supabase/notifications.sql` on the server. It **removes the open INSERT policy** (any user could write fake notifications into anyone's inbox) and adds triggers for chat messages (bursts collapse into one), roommate requests and replies, tickets, and KYC decisions.
- The app shows a live inbox (Realtime) at `/notifications`: a bell with an unread badge on Home, tap-to-open via `data.route`, swipe to delete, "Mark all read", and an on/off switch in Settings (`profiles.notifications_enabled`).
- Push (FCM) is not wired yet.

## Push notifications (FCM HTTP v1)

- **Server:** `supabase/functions/send-push` has been rewritten. Every row inserted into `notifications` triggers `push.sql` → pg_net → `send-push` (`deliver`), which pushes to all of the user's devices (`push_tokens`, plus the old `profiles.fcm_token`) and deletes dead tokens. `send` and `broadcast` now need staff or the service role (before, any signed-in user could push to anyone).
- **Secrets on the function:** `FCM_SERVICE_ACCOUNT` (full JSON from Firebase → Project settings → Service accounts → Generate new private key) and `SUPABASE_SERVICE_ROLE_KEY`.
- **App:** `PushService` asks for permission only when the user opts in (inbox banner or Settings switch), registers the token on sign-in, removes it on sign-out, and opens `data.route` when a push is tapped.
- **Web:** needs `--dart-define FCM_VAPID_KEY=...` (Firebase → Cloud Messaging → Web Push certificates). The service worker is `web/firebase-messaging-sw.js`.
- **Android:** v2's package is `shop.plazapro.plaza`. Add an Android app with that package in Firebase (the existing one is `com.plaza.plaza`) and pass its App ID as `--dart-define FCM_ANDROID_APP_ID=...`. Without it the app hides its notification switches. Signing: `android/SIGNING.md`.

## Privacy fix (`supabase/privacy_policies.sql`)

Run with `bash apply_v2.sh privacy_policies.sql` on the server. Anonymous and signed-in users can read only safe profile columns. Email, phone, matric number, FCM token and KYC document links come only from `get_my_profile()` and `get_contact_phone()`. Rented, sold, delisted listings and pending events are no longer public. **This breaks v1's `select('*')` on profiles**, so ship v2 with it.
