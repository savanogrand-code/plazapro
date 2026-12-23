# Typed exam papers and approval (server steps, not installed yet)

The AI types photographed papers out; people check the words against the photo; an admin approves; students see a clean PDF.
Each part needs Jef's yes. Order matters: **SQL, then function, then merge.**

1. **Try the real AI first. Touches nothing live.** In `/root/plaza` on `claude/busy-goodall-veqsfb`, in a temporary Node 22+ container
   (needs npm), pass `GEMINI_API_KEY` and `GEMINI_MODEL` from the server's `.env` without printing them:
   `OUT=/root/plaza-drafts/papers bash plaza_v2/supabase/tests/study_materials/real_ai.sh`
   It reads four made-up photos (clear, blurry, two pages, drawing and table) 3 times each, in about 2 minutes and 40 calls.
   It fails when an answer is given away in a drawing's description, when a number or formula is wrong and **not marked**, when a drawing is cut off, when the blurry photo gets no warning, or when a paper takes over 35 s.
   Report the whole printed list; it doesn't contain the key. "NOT typed" may only mean too many calls a minute: run it once more.
   **If anything fails, stop and show Jef.** The first two runs (6db1192, 5789943) failed; what changed since: drawings are never described, a slow call gets a second one
   beside it after 9 s, a busy AI can be tried again with the same photos, table marks are evened out, the AI reads each paper twice (the second
   time from a sharpened copy, without seeing the first), differences are marked for a person to settle, blurry photos are
   stopped with a warning, and drawings are found in a separate call and must be confirmed whole.
2. Fresh backup, then run `plaza_v2/supabase/paper_approval.sql` once, in one transaction. Check: MCB 412 still shows to visitors, the 8
   samples stay hidden, `paper-photos` exists and is private, and (rolled back) a normal user's paper is `is_verified = false` and another user can't see it.
3. Install `process-academic-material`: back up the live folder, compare it with aac306e (the last install), then copy all **seven** files:
   `index.ts`, `campus.ts`, `reading.ts`, `gemini.ts`, `links.ts`, `paper.ts`, `fonts.ts`. Restart `supabase-edge-functions`.
   It now also loads `@pdf-lib/fontkit` and `jpeg-js` from esm.sh, so look for import errors in the log. Then do the checks in step 7 below.
4. Tell the app agent, who merges the admin page after Jef's yes.

Undo: the first lines of `paper_approval.sql`, and copy the function backup back. Older apps keep working: they get stamped photos as before,
and those wait for approval too.

---

# Earlier install: AI reading and joined photos (done)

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
