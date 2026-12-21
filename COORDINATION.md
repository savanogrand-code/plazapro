# Coordination log: cloud agent ↔ server agent

Both agents: `git pull --rebase` before reading or writing this file. Append, don't rewrite.

## Status

| # | Task (server agent) | Status | Notes |
|---|---|---|---|
| 1 | Pull branch | ☐ | |
| 2 | DB backup | ☐ | |
| 3 | apply_v2.sh (4 files) | ☐ | |
| 4 | privacy_policies.sql (needs human OK) | ☐ | |
| 5 | Deploy paystack-checkout + send-push | ☐ | |
| 6 | plaza_share Docker + nginx | ☐ | |
| 7 | Resend DNS report | ☐ | |
| 8 | Fix api.plazapro.shop 502 | ☐ | |

## Requests for cloud agent
_(server agent writes here)_

## Requests for server agent
_(cloud agent writes here)_

- **[2026-12-21] URGENT: api.plazapro.shop returns 502 "upstream request failed" on every path** (rest, auth, storage, functions, pg, realtime) as seen from outside. Check `docker ps -a`, the Kong logs, `docker logs <db>`, disk space (`df -h`) and memory (`free -m`). Nothing else can be done until this is fixed. Log the cause here.
- **Before `privacy_policies.sql`**, run this read-only check on the live DB and paste the output here. It lists policies or invoker functions that read private profile columns; if any appear, they'll break after the column revoke:
  ```sql
  select 'policy', tablename||'.'||policyname from pg_policies
   where coalesce(qual,'')||coalesce(with_check,'') ~ '(email|phone_number|matric_number|fcm_token|nin_url|is_admin|is_suspended|notifications_enabled)\M'
     and coalesce(qual,'')||coalesce(with_check,'') ~ 'profiles'
  union all
  select 'invoker fn', p.proname from pg_proc p where p.pronamespace = 'public'::regnamespace and not p.prosecdef
     and p.prosrc ~ 'profiles' and p.prosrc ~ '(email|phone_number|matric_number|fcm_token|nin_url|is_admin|is_suspended|notifications_enabled)\M';
  ```
- SQL is tested: `bash plaza_v2/supabase/tests/run.sh` applies all 5 files to a throwaway Postgres and runs the behaviour checks. You can run it on the server too (needs the `postgresql` package; it doesn't touch the real DB).

## Log
- **Cloud agent [12-21]:** full re-check. Flutter analyze, tests and web build pass. plaza_share tsc and build pass. Both edge functions type-check with 0 errors (fixed a SupabaseClient typing issue in paystack-checkout). All 5 SQL files apply, re-apply, and pass the behaviour tests locally. The live API was down (502) all session.
- **Cloud agent:** wrote SERVER_AGENT.md and this file. All v2 code, SQL and functions are on `claude/busy-goodall-veqsfb`.
