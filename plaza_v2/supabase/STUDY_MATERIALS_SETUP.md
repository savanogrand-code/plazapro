# Study materials for every campus (server steps)

Installs one updated function. No database change. Needs Jef's yes first.
Until this is done, papers for every campus are still stamped "Federal University of Lafia".

1. In `/root/plaza`, pull `claude/busy-goodall-veqsfb`.
2. Back up the live copy:
   `cp -a /root/plaza-infra/supabase/volumes/functions/process-academic-material /root/backups/process-academic-material_$(date +%F_%H%M)`
   If the function isn't at that path, stop and find the real one with `docker inspect supabase-edge-functions`.
3. Compare the live `index.ts` with the version in git before this change. If it differs, stop and report the difference.
4. Copy **both** files, `index.ts` and `campus.ts`, from `supabase/functions/process-academic-material/`.
   Copy only this folder; leave the other functions alone.
5. Restart only the functions: `docker restart supabase-edge-functions`
6. Check, without publishing anything:
   - a call with `{"campusId":"nope"}` and the service key returns 400, "This campus isn't on Plaza."
   - a call with `{"action":"solve-question","question":"test","campusId":"unilag"}` returns 200.
   - the function's log has no import error for `campus.ts`.
7. To undo: copy the backup back and restart again.

Don't put the service key in chat or in the log. Add the result to `COORDINATION.md`.
