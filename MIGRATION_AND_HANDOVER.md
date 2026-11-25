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

## 5. Next Steps for Contabo Server Migration

To complete moving the backend from Supabase Cloud to this Contabo VPS:

### Step A: Export Database Dump from Supabase Cloud
Run the following on this server to pull the complete schema and data:
```bash
docker run --rm -v /root/plaza:/dump postgres:16 pg_dump \
  -h aws-0-eu-west-1.pooler.supabase.com \
  -p 6543 \
  -U postgres.uroekdmwwuqfllalhbma \
  -d postgres \
  --clean --if-exists --no-owner --no-privileges \
  -F c -f /dump/supabase_cloud_backup.dump
```

### Step B: Launch Self-Hosted Supabase Stack
Deploy Supabase Docker Compose stack (PostgreSQL, GoTrue/Auth, PostgREST, Realtime, Storage, Kong, Studio):
```bash
cd /root/plaza/supabase/docker
cp .env.example .env
# Configure environment variables (POSTGRES_PASSWORD, JWT_SECRET, ANON_KEY, SERVICE_ROLE_KEY)
docker compose up -d
```

### Step C: Restore Database Dump
Restore the backup into the new local Postgres container:
```bash
docker exec -i supabase-db pg_restore \
  -U postgres -d postgres --clean --if-exists /dump/supabase_cloud_backup.dump
```

### Step D: Expose via Cloudflare Tunnel or Caddy
Route incoming traffic from `api.plazapro.shop` to Kong on port 8000.
Flutter web and mobile apps will point `AppConstants.supabaseUrl` to `https://api.plazapro.shop`.
