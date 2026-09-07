# 🚀 Plaza FULAFIA: Master Launch Roadmap

## ✅ Phase 1: V1 Core Launch (Completed)
This phase focused strictly on building a stable, blazing-fast, and trustworthy core loop for FULAFIA students.

* **Performance & Speed**
  * Built an instant-load Offline Caching Engine using `SharedPreferences` (Stale-While-Revalidate).
  * Repaired the N+1 database drain in the Chat system (now batches profiles + listings).
  * Replaced all raw image calls with optimized `Cloudinary CDN` thumbnails and cached images.
  * Optimized queries to push filtering to Supabase instead of downloading the whole database.

* **UI/UX Polish**
  * **Home Screen**: Removed the bulky grid and replaced it with a sleek, horizontal YouTube-style Pill Menu.
  * **Trending Market**: Converted the static grid into an auto-scrolling sideways Carousel.
  * **Profile Screen**: Nixed the ugly badges and built a clean, Airbnb-style layout.
  * **Trust Metrics**: Implemented a sleek horizontal Trust Row (`★ 4.9 Rating • 12 Deals • 5 Listings`) and added Reviewer Avatars.
  * **Universal States**: Replaced raw database exception text with beautiful Skeleton Loaders, Error Views, and Empty States.

* **Core Functionality**
  * **Map Accuracy**: Strictly filtered pins to only show real GPS coordinates (no more random scattering).
  * **Post-Upload Editing**: Landlords and Sellers can now edit titles, descriptions, and manually toggle posts as "Sold/Rented".
  * **Launch Locking**: Locked down inactive features (Food, Events, Study) with "Coming Soon" hype badges.

---

## 🏗️ Phase 2: Post-Launch & Community Growth (Next 1-2 Months)
Once V1 is stable and students are actively trading and renting, we turn on the hype features.

* **Push Notifications Engine**
  * Implement Firebase Cloud Messaging (FCM) or Supabase Webhooks.
  * Real-time alerts for Chat Messages, Offer Acceptances, and Saved Search matches (e.g., "A new Lodge in your budget was just posted!").
* **Campus Food & Delivery**
  * Unlock the **Food Module**.
  * Add cart functionality and a simple WhatsApp checkout integration for campus chefs.
* **Campus Events & Ticketing**
  * Unlock the **Events Module**.
  * Allow students to sell tickets with basic QR code generation for entry scanning.

---

## 💰 Phase 3: Monetization & Scaling (Months 3-6)
Scaling the platform into a revenue-generating ecosystem for Savanogrand.

* **Premium Listings & Visibility**
  * **Bump to Top**: Allow sellers and landlords to pay a small fee to bump their listing to the top of the feed or the "Featured" section.
  * **Verified Host Subscriptions**: A monthly subscription for premium landlords that unlocks unlimited active listings and priority placement.
* **Transaction Fees & Escrow**
  * Take a small platform cut (e.g., 2-5%) on Event Ticket sales and Food/Service transactions processed through the app.
  * Implement an in-app wallet or secure payment gateway for campus transactions.
* **Academics & Notes Marketplace**
  * Unlock the **Study Module**.
  * Allow top students to upload PDFs and charge a micro-fee for their study materials, with Plaza taking a platform fee.
