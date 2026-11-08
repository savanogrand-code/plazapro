# Plaza Super-App Database Scripts

This directory contains the unified, production-ready PostgreSQL scripts for the **Plaza Campus Super-App** (built for Supabase).

---

## 🚀 Quick Start (Single-Click Setup)

If you are setting up a new Supabase project or refreshing your database:

1. Open your **[Supabase Dashboard](https://supabase.com/dashboard)**.
2. Select your project and navigate to the **SQL Editor** tab (left sidebar).
3. Open [`00_COMPLETE_ALL_IN_ONE.sql`](./00_COMPLETE_ALL_IN_ONE.sql).
4. Copy the entire contents, paste them into the SQL Editor, and click **RUN**.

---

## 📁 Sequential Run (Step-by-Step)

If you prefer to execute the migrations individually in modular stages:

| File | Order | Description |
|---|---|---|
| [`01_master_schema.sql`](./01_master_schema.sql) | **1** | Creates extensions, all 32 tables, foreign keys, constraints, and B-tree indexes. |
| [`02_functions_and_triggers.sql`](./02_functions_and_triggers.sql) | **2** | Creates security definer functions (`is_admin`, `is_super_admin`, `is_moderator`), profile auto-provisioning trigger, role & KYC protection triggers, and analytics RPC. |
| [`03_row_level_security.sql`](./03_row_level_security.sql) | **3** | Enables RLS on all tables, enforces immutable financial ledger, scopes notifications, protects chat privacy, sets up storage buckets (`verification-docs`, `chat-media`, etc.), and enables Realtime replication. |
| [`04_fulafia_seed_data.sql`](./04_fulafia_seed_data.sql) | **4** | Seeds FULAFIA campus data, verified past questions (GST 111, GST 112, MTH 111, CHM 111, PHY 111, GST 113), campus kitchens, dining menus, and verified lodges. |

---

## 👑 Super-Admin Setup

After running the schema and registering your account in the Plaza mobile/web app:

1. Open [`05_admin_superuser_setup.sql`](./05_admin_superuser_setup.sql).
2. Replace `'YOUR_REGISTERED_EMAIL_HERE'` with your registered email address.
3. Click **RUN** in the Supabase SQL Editor.
4. Your account is immediately promoted to `super_admin` with approved KYC verification.

---

## 🛡️ Security Hardening Implemented

- **Private KYC Vault (`user_kyc`):** NIN scans, student IDs, and selfies are stored in a private table with zero public exposure (F9).
- **Service-Role Isolation:** Event tickets (`event_tickets`) and financial transactions (`transactions`) can only be inserted by server-side Edge Functions with `service_role` credentials (F6 & F18).
- **Role Elevation Guard:** Triggers enforce that only a `super_admin` can promote users to administrative roles, and unverified users cannot modify `verification_status` (F2 & F5).
- **Rate Limiting Storage:** Sliding-window rate limiting table (`rate_limits`) isolated from public access (F17).
- **Storage Path Verification:** KYC document uploads require the storage folder path to match `auth.uid()` (F10).
- **Chat Privacy:** Realtime subscriptions and message tables are strictly participant-scoped (F3).
