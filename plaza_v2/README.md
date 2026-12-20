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
Phase 2: roommates, events and ticketing, academics, push notifications.
Phase 3: Paystack, food and services, escrow.
In the app, the Roommates and Events entries show "coming in the next update".

## Verification and avatars
- Documents upload to the **private** `verification-docs` bucket, saved as `<uid>/<type>-<ts>.<ext>`. Only the object path goes into `user_kyc`, never a long-lived signed URL. Admin tools should create short-lived signed URLs when someone needs to view a document.
- The submission is upserted into `user_kyc` (`status = 'pending'`).
- The status shown in the app comes from `profiles.is_verified` / `verification_status` (set by admins) combined with the user's `user_kyc.status`.
- **Known server behaviour:** the `trg_protect_profile_roles` trigger stops non-admins from changing `profiles.verification_status`. v1 tried to set it to `pending` on submit, so v1 submissions threw an error after the KYC row was saved. v2 treats that profile update as best-effort and doesn't depend on it.
- Avatars upload to the public `avatars` bucket as `<uid>-<ts>.<ext>` (the same naming as v1), and `profiles.avatar_url` is updated.

## Images (Cloudinary `drjomxmbv`)
- **Upload:** listing photos are uploaded unsigned through the `plaza_listings` preset (the one v1 uses) into `plaza/marketplace` or `plaza/listings`. If Cloudinary fails, the photo goes to the Supabase `marketplace-photos` bucket instead. Override with `CLOUDINARY_CLOUD_NAME` / `CLOUDINARY_LISTING_PRESET`.
- **Delivery:** `NetImage` measures the space each image is drawn in. `optimizedImageUrl` then requests `f_auto,q_auto,c_limit,w_N` from Cloudinary, or `/storage/v1/render/image/...` from imgproxy for Supabase images. Widths are rounded up to 160px steps so nearby sizes reuse the same cached version, which keeps Cloudinary transformation counts low on the Free plan.
