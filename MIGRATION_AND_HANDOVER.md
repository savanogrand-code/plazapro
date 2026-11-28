# Plaza FULAFIA — Server Migration & Handover Guide

> **Generated on:** 2026-11-24  
> **Server:** Contabo VPS (`167.86.73.184`)  
> **Workspace:** `/root/plaza`  
> **Conversation ID:** `58f9842b-6d18-4a99-b65c-db153998e650`

---

## 1. Quick Start: Resuming Work on this Server

You can resume this exact conversation with all its context, memory, tool logs, and artifacts directly from this server:

```bash
# 1. Log into the server
ssh root@167.86.73.184

# 2. Enter the workspace
cd /root/plaza

# 3. Launch Antigravity CLI and select or resume the session:
agy
# OR resume by ID directly:
agy --resume 58f9842b-6d18-4a99-b65c-db153998e650
```

* **Conversation Database:** `/root/.gemini/antigravity-cli/conversations/58f9842b-6d18-4a99-b65c-db153998e650.db`
* **Brain & Logs Directory:** `/root/.gemini/antigravity-cli/brain/58f9842b-6d18-4a99-b65c-db153998e650/`
* **Artifacts Available:**
  - `flaws_remediation_plan.md`
  - `walkthrough.md`

---

## 2. Server Environment Details

* **Hardware:** 4 vCPUs, 8 GB RAM, 96 GB NVMe SSD (~76 GB free).
* **OS:** Ubuntu 24.04 LTS (x86_64).
* **Installed Engines:**
  - Docker v29.1.3 & Docker Compose v2.40.3
  - Git v2.53.0
  - PostgreSQL 16 image pre-pulled (`postgres:16`)
* **Existing Running Services:**
  - `pk3-app-1` (port `127.0.0.1:3000`)
  - `pk3-tunnel-1` (Cloudflare tunnel)
* **Available Ports for Plaza:**
  - `8000` (Kong / Supabase API Gateway)
  - `8002` (Supabase Studio Dashboard)
  - `5432` (PostgreSQL internal)
  - `6379` (Redis cache)

---

## 3. Codebase & Git Status

* **Branch:** `main` (clean, synced with `https://github.com/savanogrand-code/plazapro`)
* **Latest Commits:**
  - `857d5ba`: fix(landing): add OAuth redirect bridge, formatted contact submission, and unconstrained admin orientation
  - `9c3af3c`: fix(security): resolve RLS privilege escalation, edge auth bypass, and multi-target platform flaws
* **Files Remediated (31 files):**
  - All client security bypasses, PostgREST query sanitization, atomic download caches, and WCAG contrast fixes are committed and verified.

---

## 4. Live Supabase Database Status

* **Cloud Reference:** `uroekdmwwuqfllalhbma`
* **Host:** `aws-0-eu-west-1.pooler.supabase.com:6543`
* **User:** `postgres.uroekdmwwuqfllalhbma`
* **Database:** `postgres`
* **Migration Applied:** `supabase/migrations/20261115000000_security_flaws_and_hardening_patch.sql` was executed and live-verified against this database.

---

## 5. Contabo Server Migration Status (Completed)

The self-hosted Supabase stack on this Contabo VPS is **live and healthy**:

* **API Gateway:** `https://api.plazapro.shop` routed via `plaza-tunnel` -> `supabase-envoy` (`:8000`).
* **Database:** `supabase-db` (36 `public` tables migrated; `notify_waitlist_pioneer_email()` updated to `https://api.plazapro.shop/functions/v1/send-email`).
* **Edge Functions:** `supabase-edge-functions` mounted from `/root/plaza-infra/supabase/volumes/functions`.
* **Media Optimization:** `supabase-imgproxy` serving `/storage/v1/render/image/public/...` transforms.
* **Cache:** `plaza-redis` on `127.0.0.1:6379`.
