# Plaza Super-App Database Suite

Production-ready PostgreSQL scripts for the **Plaza Campus Super-App** on Supabase.

> [!NOTE]
> **Live Database Status:** The live Supabase instance (`uroekdmwwuqfllalhbma.supabase.co` on PostgreSQL 17) has already been fully migrated, reconciled, and 100% verified. All 29 tables, columns, constraints, security definers, triggers, and zero-trust RLS policies are live and active.

---

## ⚡ WHICH SCRIPT SHOULD I RUN?

### Option A: If you have an EXISTING Supabase project with tables/data (YOUR CASE)
👉 **Run [`00_LIVE_MIGRATION_AND_SYNC.sql`](./00_LIVE_MIGRATION_AND_SYNC.sql)**

This script is specifically engineered to reconcile differences on a live database:
- Safe, idempotent, non-destructive migration enclosed in `BEGIN ... COMMIT`.
- Uses `ALTER TABLE ... ADD COLUMN IF NOT EXISTS`.
- Reconciles `reviews.reviewee_id` with `target_user_id` and indexes the correct column.
- Reconciles `transactions.buyer_id` / `seller_id` with `user_id` (`ON DELETE SET NULL` to preserve financial history).
- Reconciles `offers.amount` with `offer_amount`.
- Safely expands `verification_status` ENUM (supports both `'verified'` and `'approved'`).
- Harmonizes `profiles_role_check` to accept both legacy roles (`student`, `landlord`, `both`, `guest`) and new roles (`user`, `vendor`, `moderator`, `admin`, `super_admin`).
- Seeds the `campuses` table with `'fulafia'` first so default foreign keys never fail.
- Enables RLS on all newly created tables (`rate_limits`, `campus_event_ticket_tiers`, `user_kyc`) immediately.
- Explicitly qualifies `extensions.gen_random_bytes(24)`.
- Drops duplicate/redundant indexes already enforced by `UNIQUE` constraints.

---

### Option B: If you are setting up a BRAND NEW / BLANK Supabase project
👉 **Run [`00_COMPLETE_ALL_IN_ONE.sql`](./00_COMPLETE_ALL_IN_ONE.sql)**

Creates all tables, functions, triggers, zero-trust RLS policies, and seeds FULAFIA campus data from scratch.

---

## 📁 Modular Scripts Breakdown

If you prefer to review or run scripts one-by-one:

| File | Purpose |
|---|---|
| [`00_LIVE_MIGRATION_AND_SYNC.sql`](./00_LIVE_MIGRATION_AND_SYNC.sql) | **Live Upgrade Script** for existing Supabase databases. |
| [`00_COMPLETE_ALL_IN_ONE.sql`](./00_COMPLETE_ALL_IN_ONE.sql) | **Blank Baseline Script** for fresh Supabase projects. |
| [`01_master_schema.sql`](./01_master_schema.sql) | Core tables, foreign keys, constraints, and indexes. |
| [`02_functions_and_triggers.sql`](./02_functions_and_triggers.sql) | Security definer functions (`is_admin`, `is_super_admin`, `is_moderator`), KYC status transitions, profile provisioning, and analytics RPC. |
| [`03_row_level_security.sql`](./03_row_level_security.sql) | Zero-trust RLS policies, immutable financial ledger, storage bucket permissions, and Realtime publications. |
| [`04_fulafia_seed_data.sql`](./04_fulafia_seed_data.sql) | FULAFIA campus data, verified past questions (GST 111, GST 112, etc.), dining menus, and sample lodges. |
| [`05_admin_superuser_setup.sql`](./05_admin_superuser_setup.sql) | 1-click query to promote your registered email to `super_admin`. |

---

## 👑 Super-Admin Setup (After running migration)

1. Sign up in the app with your email (e.g. `admin@plazapro.shop`).
2. Open [`05_admin_superuser_setup.sql`](./05_admin_superuser_setup.sql).
3. Replace `'YOUR_REGISTERED_EMAIL_HERE'` with your registered email.
4. Click **RUN** in the Supabase SQL Editor.
