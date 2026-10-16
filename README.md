# Plaza (FULAFIA Campus Super-App)

> **Plaza** is a hyper-localized student super-app built specifically for the **Federal University of Lafia (FULAFIA)** campus community, verified student entrepreneurs, and accredited property hosts.
>
> A product of **BT-LINKS CYBER VENTURES**  
> *BN: 8626419 | TIN: 33363106-0001*

---

## 🎨 Design Philosophy: Verdant Aesthetic

Plaza’s visual identity follows the **Verdant Design System**:
- **Backgrounds:** Warm cream (`#FAF8F3`) in light mode; Deep charcoal (`#0C0B0A` / `#161514`) in dark mode.
- **Display Typography:** Editorial serif headings powered by `GoogleFonts.instrumentSerif` & `GoogleFonts.dmSerifDisplay`.
- **Interface Typography:** Clean, modern legibility powered by `GoogleFonts.dmSans`.
- **Primary Brand Accent:** Warm Campus Amber (`#B86B00`).
- **Surface & Borders:** Crisp warm-tinted card surfaces with `#E9E1D5` subtle borders.

---

## 📱 Core Functional Modules (MVP)

1. **Campus Housing & Lodges (`/housing`):**
   - Verified student lodges, self-contain apartments, and single rooms near FULAFIA (North Gate, Permanent Site, College of Medicine).
   - Direct physical inspection booking & in-app verified inquiries.
   - Transparent rent period badges (`₦ / session`, `₦ / yr`) and no-increment security guarantees.

2. **Student Marketplace (`/marketplace`):**
   - Peer-to-peer student trading (electronics, course textbooks, lodge furniture, appliances).
   - "Sold" item state management, image galleries, and seller reputation badges.

3. **Roommate Matcher (`/roommates`):**
   - Connect with verified students sharing lodge rent and living preferences.

4. **Floating In-App Chat & Deal Vault (`/chats`):**
   - Real-time messaging with batch profile fetching.
   - Verified inquiry cards with direct listing context previews.
   - Pinned official Plaza Support channel.

5. **Profile Vault & Community Trust (`/profile`):**
   - 3-column metric stats (`Listings`, `Saved`, `Chats`).
   - "Your Plaza activity" dashboard card with recent listings & saved hostels.
   - Verified student & host identity checks.
   - Sectioned Settings & Legal transparency (`/profile-settings`).

6. **Create Vault (`CreateBottomSheet`):**
   - 2x2 modal grid for listing a home, selling items, connecting with roommates, or posting campus events.

*(Note: On-campus food delivery and academic study vault are staged for V2/V3 rollout per the launch roadmap).*

---

## 🛠️ Tech Stack & Architecture

- **Frontend:** Flutter 3.x with Dart
- **State Management:** Riverpod (`flutter_riverpod`)
- **Routing:** Declarative navigation with `go_router`
- **Backend & Auth:** Supabase (PostgreSQL, Row Level Security, Storage buckets, Realtime WebSockets)
- **Image Optimization:** Cloudinary CDN with dynamic thumbnail transforms & memory caching
- **SMS / OTP Verification:** Termii Gateway & Supabase Edge Functions

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`>=3.3.0`)
- Android Studio / VS Code with Flutter & Dart extensions
- Connected Android/iOS physical device or emulator

### Installation & Run

1. **Clone the repository:**
   ```bash
   git clone https://github.com/savanogrand-code/plazapro.git
   cd plazapro
   ```

2. **Install Flutter packages:**
   ```bash
   flutter pub get
   ```

3. **Configure environment:**
   Create or verify your `.env` file at the root:
   ```env
   SUPABASE_URL=https://<your-project>.supabase.co
   SUPABASE_ANON_KEY=<your-anon-key>
   CLOUDINARY_CLOUD_NAME=<your-cloud-name>
   ```

4. **Run code analysis:**
   ```bash
   flutter analyze lib/
   ```

5. **Run the app on device:**
   ```bash
   flutter run --dart-define-from-file=.env
   ```

---

## 📂 Project Structure

```
lib/
├── core/
│   ├── constants/       # App constants, campus locations, assets
│   ├── router/          # GoRouter configuration & routes
│   ├── services/        # SMS (Termii), push, local storage
│   ├── theme/           # AppTheme, PlazaThemeExtension (Verdant colors, typography)
│   └── utils/           # Cloudinary helpers, location calculations
├── features/
│   ├── auth/            # Welcome, Login, Register, Role Selection, Splash
│   ├── chat/            # Chat inbox, Chat conversation, Deal negotiation
│   ├── create/          # Create bottom sheet & posting menus
│   ├── favorites/       # Saved vault & collections
│   ├── home/            # Main campus discovery feed
│   ├── housing/         # Lodge listings, filters, lodge detail, inspection
│   ├── marketplace/     # Student marketplace feed & detail
│   ├── profile/         # User profile, Edit profile, Settings, Reviews
│   ├── roommates/       # Roommate finder & requests
│   └── verification/    # Student ID & Landlord KYC submission
└── shared/              # PlazaButton, badges, dialogs, empty states
```

---

## 📄 License & Ownership

Plaza is proprietary software owned and operated by **BT-LINKS CYBER VENTURES**. All rights reserved.
