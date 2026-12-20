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
```

## Design changes from v1 (Verdant 2.0)
- Same identity: cream and charcoal backgrounds, amber accent, Instrument Serif headings, DM Sans body text.
- `amberInk` (#8A5000) is used for amber *text*, so it passes WCAG AA contrast. v1's #B86B00 on cream fails for body text.
- One token set (`tokens.dart`) replaces v1's two overlapping theme systems (app_* and campus_*).
- Every screen has loading skeletons, empty states and error states with a retry button.
- The layout adapts to screen width: a bottom bar on phones, a navigation rail at 840px and wider, and a two-column detail page on desktop.

## Not built yet (next passes)
Phase 1: student ID verification and avatar upload.
Phase 2: roommates, events and ticketing, academics, push notifications.
Phase 3: Paystack, food and services, escrow.
In the app, the Roommates and Events entries show "coming in the next update".
