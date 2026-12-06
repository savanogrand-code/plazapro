# 🚀 Plaza FULAFIA: Master Launch Roadmap

> **Target Campus:** Federal University of Lafia (FULAFIA), Nasarawa State, Nigeria  
> **Brand Identity:** Verdant Design System (Warm cream `#FAF8F3`, Editorial Serif headings, Amber `#B86B00`)  
> **Corporate Operator:** BT-LINKS CYBER VENTURES (BN: 8626419 | TIN: 33363106-0001)

---

## ✅ Phase 1: Core MVP & Verdant Alignment (Completed)

This phase establishes the foundational super-app loop for FULAFIA students and accredited property hosts with 0 lint/analyzer errors.

* **Aesthetic & Design Alignment (Verdant)**
  * **Global Theme:** Light `#FAF8F3` warm cream & Dark `#0C0B0A` deep charcoal palette with `PlazaThemeExtension`.
  * **Typography:** Integrated `GoogleFonts.instrumentSerif` & `GoogleFonts.dmSerifDisplay` for headers with `GoogleFonts.dmSans` body.
  * **Welcome & Splash:** Warm branded lockup, rounded hero image banner, dual amber/surface buttons, legal footer.
  * **Create Bottom Sheet:** 2x2 action card grid (List home, Sell item, Connect roommates, Create event) with amber icon circles and trust footer.
  * **Settings Screen:** Grouped sections (`ACCOUNT`, `PREFERENCES`, `PRIVACY & SECURITY`, `SUPPORT`, `ABOUT`) with corporate disclosure.
  * **Chat Inbox:** Pinned Plaza Support row with gold "P" badge, category filter pills (`All`, `Marketplace`, `Housing`), and circular amber FAB.
  * **Profile Screen:** Centered identity header, verified check badge, 3-column stats bar (`Listings | Saved | Chats`), and "Your Plaza activity" card.
  * **Housing Screen:** Rounded capsule pills (`All`, `Hostels`, `Apartments`, `Rooms`, `Verified Only`).

* **Performance & Speed**
  * Stale-While-Revalidate caching engine using `SharedPreferences`.
  * Eliminated N+1 query patterns in Chat by batch-fetching user profiles and listing previews.
  * Integrated Cloudinary CDN transforms for thumbnails and detail images.
  * Server-side filtering on Supabase to minimize mobile data consumption.

* **Core Functionality**
  * **Housing Discovery:** Lodge feed with direct inspection scheduling & inquiry routing.
  * **Marketplace:** Peer-to-peer student trading with "Sold" state management and price formatting.
  * **Saved Vault:** Multi-category bookmarking for hostels, gear, and study materials.
  * **Verification:** Student ID submission with pending/review/verified badge feedback.

---

## ✅ Phase 2: Community Expansion & Realtime Engine (Completed)

* **Push Notifications & Live Heartbeats**
  * Supabase Realtime WebSockets & FCM integration (`send-push` edge function + course publish alerts).
* **Campus Events & Ticketing**
  * **Events Module** (`/events`) with digital QR ticket passes and Gatekeeper scanner.
* **Campus Study Vault**
  * **Academics Module** (`/academics`) with department/course filtering, AI study assistant, and Offline Study Vault.
* **Roommate Matching Engine**
  * **Roommates Module** (`/roommates`) with lifestyle quiz & handshake requests.

---

## 🏗️ Phase 3: Monetization & Campus Scaling (In Progress)

* **Premium Listing Placements**
  * **Monetization Module** (`/monetization`) & Paystack checkout edge function (`paystack-checkout`) with HMAC webhook verification, authoritative boost tier pricing, and user JWT enforcement.
* **Email, Realtime & Media Upgrades (Completed)**
  * Unified Resend verified subdomains, server templates, `email_logs`, and deal receipt triggers.
  * Enabled `supabase_realtime` publication for `campus_announcements`, `conversations`, `messages`, `notifications`, and `offers`.
  * Marketplace full-screen photo gallery viewer and optional item video upload/playback.
* **Infrastructure & CI/CD Hardening (In Progress)**
  * Self-hosted Supabase on Contabo VPS (`api.plazapro.shop`) with automated daily DB & storage backups (`/root/plaza-infra/scripts/backup.sh`).
  * CI/CD (`security_check.yml`, `build-apk.yml`) with unit test execution, migration checks, and production Android keystore support.
* **Campus Delivery & Food**
  * **Food Module** (`/food`) and **Services Module** (`/services`) implemented in app; ongoing vendor onboarding.
* **In-App Escrow & Campus Wallet**
  * Server-side `transactions` & `payments` tables active; full escrow release workflows & production scale tuning ongoing.
