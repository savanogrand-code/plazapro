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

## 🏗️ Phase 2: Community Expansion & Realtime Engine (Current Next Steps)

* **Push Notifications & Live Heartbeats**
  * Supabase Realtime WebSockets & FCM integration for instant chat messages and deal alerts.
  * Alerts for saved search matches (e.g. "A new hostel matching your North Gate budget was just posted!").
* **Campus Events & Ticketing**
  * Unlock the **Events Module** (`/events`).
  * Direct student ticketing with digital QR codes for campus entry check-in.
* **Campus Study Vault**
  * Unlock the **Academics Module** (`/study`).
  * Department and course-code filtered past questions, lecture handouts, and slide reader.

---

## 💰 Phase 3: Monetization & Campus Scaling (Months 3-6)

* **Premium Listing Placements**
  * **Bump to Top:** Enable sellers and lodge owners to promote listings for high visibility.
  * **Verified Host Subscriptions:** Monthly package for off-campus hostel managers with bulk listing tools.
* **Campus Delivery & Food**
  * Unlock the **Food Module** (`/food`).
  * Ordering and WhatsApp checkout for campus student chefs and tuck shops.
* **In-App Escrow & Campus Wallet**
  * Secure student escrow for high-value gear purchases (laptops, generators, phones).
