# Study materials: AI reading and joined photos (server steps)

Updates one function. No database change. Needs Jef's yes first.
Install this **after** the matching admin page is live: the older page fills blanks with "GST 111".

Why: Google shut down the `gemini-1.5-flash` model in September 2025, so every AI call failed silently.
The function now uses `gemini-3.1-flash-lite`, then `gemini-3.5-flash` if the first is retired, busy or slow.
`GEMINI_MODEL` puts another model first.

1. In `/root/plaza`, pull `claude/busy-goodall-veqsfb`.
2. Back up the live folder:
   `cp -a /root/plaza-infra/supabase/volumes/functions/process-academic-material /root/backups/process-academic-material_$(date +%F_%H%M)`
3. Compare the live files with 6f71109 (the last install). If they differ, stop and report.
4. Copy all **five** files from `supabase/functions/process-academic-material/`:
   `index.ts`, `campus.ts`, `reading.ts`, `gemini.ts`, `links.ts`. Leave the other functions alone.
5. Check that the key reaches the functions, without printing it:
   `docker exec supabase-edge-functions sh -c '[ -n "$GEMINI_API_KEY" ] && echo set || echo missing'`
   If it is missing, tell Jef. He adds `GEMINI_API_KEY` himself to the server's `.env`, never in chat. The container must then be
   recreated (`docker compose up -d functions`), because a restart doesn't read new values.
6. `docker restart supabase-edge-functions`
7. Check, without publishing anything:
   - `{"action":"solve-question","question":"What is photosynthesis?"}` returns `"aiAnswered":true` and a real answer.
     If it is false, the function's log now gives the reason, on a line starting with `Gemini`. Report that line.
   - `{"campusId":"nope"}` still returns 400.
   - no import error in the log.
   - `docker exec supabase-edge-functions printenv SUPABASE_PUBLIC_URL` prints `https://api.plazapro.shop`.

   Optional, touches nothing live: `bash plaza_v2/supabase/tests/study_materials/run.sh` (Node 22+).
8. To undo: copy the backup back and restart.

Don't put any key in chat or in the log. Add the result to `COORDINATION.md`.
