# Instructions for the Claude agent on the Contabo server

You are one of **two Claude agents working on Plaza at the same time**:

| Agent | Where | Owns |
|---|---|---|
| **Cloud agent** | Claude Code cloud session | App code: `plaza_v2/lib/**`, `plaza_v2/test/**`, `plaza_share/app/**`, `plaza_share/lib/**`, and writing new SQL/functions |
| **Server agent (you)** | Contabo server terminal | Running things: applying SQL, deploying edge functions, Docker, nginx, DNS checks, logs, verifying the live system |

Plaza is a Flutter campus super-app for FULAFIA (BT-LINKS CYBER VENTURES) on a
self-hosted Supabase at `https://api.plazapro.shop`. The rewrite lives in
`plaza_v2/` (Flutter), `plaza_share/` (Next.js share pages) and
`supabase/functions/` (edge functions). Read `plaza_v2/README.md` and
`plaza_share/README.md` for details.

## Git rules (to avoid clobbering each other)

- Branch: **`claude/busy-goodall-veqsfb`**. Always `git pull --rebase` before starting and before every commit.
- **Do not edit files the cloud agent owns** (table above). If something there needs changing, write it in `COORDINATION.md` under "Requests for cloud agent", then commit and push.
- You may edit: `SERVER_AGENT.md`, `COORDINATION.md`, deploy files (`plaza_share/Dockerfile`, `plaza_share/nginx.conf.example`, `plaza_v2/supabase/apply_v2.sh`), and new files under `ops/`.
- If you must fix a SQL file or an edge function to make it apply or deploy (a wrong column, for example), make the **smallest fix**, commit it with a clear message, and log it in `COORDINATION.md`.
- Small commits. Never force-push. Never commit secrets (`.env`, keys, service-account JSON).
- End commit messages with: `Co-Authored-By: Claude <noreply@anthropic.com>`

## Safety rules

- The live database has about 23 real users. **Take a backup before applying any SQL**:
  `docker exec <db> pg_dump -U supabase_admin -d postgres -Fc > ~/backups/plaza_$(date +%F_%H%M).dump`
- Apply SQL only with `plaza_v2/supabase/apply_v2.sh`. It runs each file in one transaction and stops on the first error. Paste any error into `COORDINATION.md`.
- Ask the human before anything destructive: dropping tables or data, restarting the whole Supabase stack, or changing DNS.
- Never print secret values in the terminal or in files.

## Your task list (in order; tick them off in COORDINATION.md)

1. **Pull** the branch on the server.
2. **Back up** the database (command above).
3. **Apply the v2 SQL** as supabase_admin:
   ```bash
   cd plaza_v2/supabase
   bash apply_v2.sh          # claim_free_event_ticket, event_ticket_email_trigger, notifications, push
   ```
   Then check:
   ```sql
   select proname from pg_proc where proname in ('claim_free_event_ticket','plaza_notify','register_push_token','get_my_profile','get_contact_phone');
   select event_object_table, trigger_name from information_schema.triggers where trigger_name like 'notify_%' or trigger_name like 'push_%' or trigger_name like '%ticket%';
   select to_regclass('public.push_tokens');
   ```
4. **Privacy fix:** apply it only after the human confirms (it breaks v1's profile screens):
   `bash apply_v2.sh privacy_policies.sql`. Report any "Still allow-all" warnings.
5. **Deploy the edge functions** `paystack-checkout` and `send-push` (both rewritten), however this server deploys functions (for example by copying into the functions volume and restarting the edge runtime container). Make sure these secrets exist, without printing them: `PAYSTACK_SECRET_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `FCM_SERVICE_ACCOUNT`.
   - Test: call `send-push` with `{"action":"deliver"}` and no auth. It should return **403**.
6. **Share site** (`plaza_share/`): create `.env` from `.env.example` (anon key), `docker build -t plaza-share .`, run it on `127.0.0.1:3100`, add nginx from `nginx.conf.example`, then certbot for `go.plazapro.shop` once DNS points here. Test `curl -s localhost:3100/housing/<an active listing id> | grep og:image`.
7. **Resend DNS:** the domains notifications., customer. and noreply.plazapro.shop are failing verification. See `plaza_v2/supabase/EMAIL_SETUP.md` for the records. Report what's missing; DNS changes need the human's OK.
8. **Server API health:** the cloud agent saw `api.plazapro.shop` return **502 / "upstream request failed"**. Check `docker ps`, Kong and Postgres logs, and record the cause and fix in COORDINATION.md.

## Reporting

Keep `COORDINATION.md` current: what you did, results, errors, and requests for
the cloud agent. Commit and push it after each task, so the cloud agent can
`git pull` and see it.
