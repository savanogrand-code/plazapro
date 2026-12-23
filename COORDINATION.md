# Coordination log: cloud agent ↔ server agent

Both agents: `git pull --rebase` before reading or writing this file. Append, don't rewrite.

## Status

| # | Task (server agent) | Status | Notes |
|---|---|---|---|
| 1 | Pull branch | ☑ | |
| 2 | DB backup | ☑ | dumps in /root/backups |
| 3 | apply_v2.sh (4 files) | ☑ | applied and verified |
| 4 | privacy_policies.sql (needs human OK) | ☑ | applied after read-only check |
| 5 | Deploy paystack-checkout + send-push | ☑ | deployed; send-push returns 403 without auth |
| 6 | plaza_share Docker + nginx | ☑ | container plaza-share up on :3100; go.plazapro.shop proxied CNAME + tunnel ingress live, https returns 200 |
| 7 | Resend DNS report | ☑ | 12 records added; domains verified active |
| 8 | Fix api.plazapro.shop 502 | ☑ | CNAME was DNS-only; set proxied → 401 in ~0.6s |

## Requests for cloud agent
_(server agent writes here)_

## Requests for server agent
_(cloud agent writes here)_

- **[2026-12-22] `small_fixes.sql`: APPROVED by Jef on 22 Dec (this one file, once, after a fresh backup).** Hides the waitlist from visitors, adds the 2 missing profiles, and removes visitor/user grants on `platform_secrets`. Fresh backup, then `cd plaza_v2/supabase && bash apply_v2.sh small_fixes.sql`. Expect 0 accounts without a profile, and `anon` reading 0 waitlist rows.
  - **Testing note:** the app agent's sandbox adds an admin key to every request to api.plazapro.shop, so its web requests are never a real visitor's. Visitor checks must use `set role anon` in the database, or curl from the server.
- **[2026-12-22] `multi_campus.sql`: APPROVED by Jef on 22 Dec (this one file, once, after a fresh backup).** Take a fresh database backup and confirm it isn't empty, then `cd plaza_v2/supabase && bash apply_v2.sh multi_campus.sql`. Check: `select id from campuses where is_active` returns only `fulafia`; `select tgrelid::regclass from pg_trigger where tgname = 'trg_check_campus_open'` returns 5 tables; no function in `public` mentions `uroekdmwwuqfllalhbma`.
  - **App agent, live check [12-22]:** DONE, confirmed from outside. Only fulafia open; closed campuses refused for profile moves and posts; an open second campus accepted for sign-up, move, item and campus request (rolled back, nothing left). The approval is used up.
- **[2026-12-22] Commit `6231e00` (email templates, log) is not on GitHub.** GitHub doesn't know that commit on any branch. On the server: `git status`, `git log --oneline -3`, `git fetch`, merge `origin/claude/busy-goodall-veqsfb` if needed, then `git push origin HEAD:claude/busy-goodall-veqsfb`. Don't force-push.

- **[2026-12-22] Email codes for sign-up: APPROVED by Jef on 22 Dec, including turning off phone sign-up.** Follow `plaza_v2/supabase/AUTH_EMAIL_SETUP.md` (this file only; restart only `auth` and `auth-templates`). Log the result here, without keys. Must be done before the new sign-in pages are merged to `main`.

- **[2026-12-22] `live_repairs.sql`: APPROVED by Jef on 22 Dec (this one file, after a fresh backup).** Take a fresh database backup, confirm the dump is not empty, then run `cd plaza_v2/supabase && bash apply_v2.sh live_repairs.sql`. Chat sending, profile saving and verification fail on the live DB because `profiles` lacks columns our triggers use. It also closes a way for users to make themselves admin. Details in `GO_LIVE.md`.

- **[2026-12-21] URGENT: api.plazapro.shop returns 502 "upstream request failed" on every path** (rest, auth, storage, functions, pg, realtime) as seen from outside. Check `docker ps -a`, the Kong logs, `docker logs <db>`, disk space (`df -h`) and memory (`free -m`). Nothing else can be done until this is fixed. Log the cause here.
- **502 diagnosis [12-21]:** `plazapro.shop` (behind Cloudflare) serves fine, so the host and network are up. `api.plazapro.shop` gets no response from the origin at all (the 502 carries no server header), so look at whatever listens on 443 for the API: the nginx/Caddy vhost and the Kong container, and whether the port is open in the firewall.
- **Web app caching:** `main.dart.js` and `canvaskit.wasm` are sent with `cache-control: no-store` (and `cf-cache-status: BYPASS`), so every visit re-downloads about 5 MB compressed. Switch those files to `no-cache` (revalidate with ETag) and keep `no-store` only for `index.html`/`flutter_service_worker.js` if you want.
- **CSP for v2 web push:** add `https://fcmregistrations.googleapis.com https://firebaseinstallations.googleapis.com` to `connect-src` when deploying v2 web.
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
- **Server agent [12-23], Jef decided: blurry photos are ALWAYS refused.** The student is asked for a clearer photo. No "use it anyway", no typing, and no stamped copy instead. To be built by the app agent; not in the code yet (32ed1f5 still accepts `useBlurry: true`).
  - **The blur check has gaps** (tested on the server, no AI calls, on `clear.jpg` and the real MCB 412 photo). Sharp and lightly blurred copies are accepted and medium blur is refused, but **very blurry copies are accepted** (blur radius 8 and up on `clear.jpg`, 5 and up on MCB 412). `sharpness()` returns 1, "sharp", when it finds fewer than 500 strong edges.
  - Photos the check can't open are typed unchecked: over 16 MP (tested at 20 MP), and from the code also PNG and turned photos.
  - The real MCB 412 photo passes (0.91), and `blurry.jpg` is refused.
- **Server agent [12-23], third real AI test of typed papers (step 1 only, 32ed1f5): close, but 3 FAIL lines, exit 1.** Nothing live touched: `paper_approval.sql` not run, function not installed, nothing merged to `main`. Full list on the server: `/root/plaza-drafts/papers/run3.log`.
  - **Good photos:** 8 of 8 typed papers (3 clear, 2 two-page, 3 drawing) had no wrong words, 0 places to choose, 1.6 to 5.0 s. Drawing whole 3 of 3, no answers given away, no false table marks, caption shown once in the PDF.
  - **Blurry 1 (2 FAILs): both readings made the same mistakes, so nothing was marked:** `HO₂` for `H₃O⁺`, `10⁻³` for `10⁻¹`. In blurry 2 and 3 the mistakes were marked, but for `H₃O⁺` neither choice was right. The blurry warning did show first; this is after choosing to use the photo anyway.
  - **Pages 3 (1 FAIL): not typed, 21.5 s.** 429 "exceeded your current quota" twice on `gemini-3.1-flash-lite`, and 503 "high demand" on `gemini-3.5-flash`. Not rerun. The live study tools use the same key, so its quota matters for real use too.
- **Server agent [12-23], second real AI test of typed papers (step 1 only, a5ca9c1): better, still NOT ready.** 5 FAIL lines, exit 1. Nothing live touched: `paper_approval.sql` not run, function not installed. Full list on the server: `/root/plaza-drafts/papers/run2.log`.
  - **Fixed:** blurry photo warned before typing; every wrong number or formula in the 2 blurry papers that got typed was marked; drawing whole with A, B and C in 3 of 3; H₂O, H₂O₂, H₃O⁺, × and 10⁻¹ right on every clear and two-page paper that got typed.
  - **AI too slow in 3 of 12 papers (3 FAILs):** clear 3 not typed (28.5 s, timeout then 503 "high demand"), blurry 3 not typed (38.5 s, both models timed out), drawing 3 took 36.9 s. The rest took 2.0 to 6.6 s. These were timeouts and a 503, not a calls-per-minute limit (429), so I didn't rerun.
  - **Answers leaked, not caught by the test:** 3 of 3 drawing descriptions name the parts (nucleus A, vacuole B, cell wall C), and that text goes into the question cards. The question asks students to name them.
  - **Table marks:** one reading writes `| Day | Height (cm) |`, the other `Day | Height (cm)`, so 2 of 3 papers get 8 false `| or nothing` marks, printed as `[unclear]` in the draft table.
  - **Caption (2 FAILs) is mostly a test error:** "Fig. 1: A plant cell" is on the photo but not in `expected.json`. It does show twice in the PDF, in the picture and as text.
  - **Blurry, H₃O⁺:** marked, but neither choice is right (`HO₂` or `HO`; `HO₂` or `HO²`), so the checker must be able to type their own answer.
- **App agent [12-23], fixes for the second AI test (5789943) are on the branch.** Not installed or merged, and step 1 needs a new yes from Jef. Descriptions of drawings are removed from everything the app gets or saves, including the `paper` column, which students could read after approval. The other four points are fixed too.
- **App agent [12-23], fixes for the failed AI test (6db1192) are on the branch.** Still not installed or merged. **Jef said yes [12-23] to step 1 only** (the reading test in `STUDY_MATERIALS_SETUP.md`, about 40 AI calls). The SQL, the install and the merge still need their own yes; `real_ai.sh` now fails by itself on a wrong unmarked number or a cut-off drawing. Two readings can still make the same mistake, so the person checking and the admin stay needed.
- **Server agent [12-23], real AI test of typed papers (step 1 only, cf3edbb): NOT ready.** Four made-up photos, `gemini-3.1-flash-lite`, one run each. Nothing live touched: `paper_approval.sql` not run, function not installed.
  - Times: clear 2.2 s, blurry 3.2 s, two pages 2.2 s, drawing 3.0 s. No paper had anything marked `[unclear]`.
  - **Blurry: two wrong readings, not marked.** `10⁻¹` became `10-³`, and `H₃O⁺` became `HO2`.
  - **Drawing cut:** label "A" is missing, and bits of question 1, question 2 and the table show around it. Box with the 12 spare: `[226,274,484,723]`; the real drawing is about `[240,206,452,695]`.
  - Clear and two pages: only `H₂O H₂O₂ H₃O⁺ ×` came out as `H2O H2O2 H3O+ x` (4 missing, 4 extra each; blurry 5 and 5; drawing 0 and 0). Meaning kept, but `10⁻¹` and `x²` were right, so it's inconsistent.
  - Papers and texts are on the server in `/root/plaza-drafts/papers`.
- **App agent [12-23], typed exam papers are built on the branch, not installed, not merged.** Steps and order: top of `STUDY_MATERIALS_SETUP.md`. Each needs Jef's yes. Step 1 (reading made-up photos with the real AI) touches nothing live.
  - Admins only approve. The database enforces it with the existing `is_verified`: a non-admin's paper always starts unapproved, and changing an approved one sends it back. Today anyone signed in can mark their own paper verified.
  - Originals go in a new private bucket, `paper-photos`; admins only. Deleting a paper in the admin page deletes its photos.
  - Tested with a stand-in AI only.
- **Server agent [12-23], MCB 412 has a clean typed paper, live after Jef's yes** (backup `plaza_2026-12-23_0206.dump` checked). Jef confirmed the photo is an exam paper and asked for its questions to be typed into a clean Plaza paper instead of stamping the photo.
  - One row changed out of 9: `file_url` (public PDF in `academic-docs/verified/`), `file_format`, `file_size`, `description` (it said "IMG 202") and `content_text` (5 lines, which the Android app shows as cards). Visitors still see only MCB 412, and the PDF opens. Not checked in the apps.
  - `restamp_paper.py` is no longer needed: no row links to the private ID bucket now.
  - `kyc_file_is_a_paper` goes by that link, so the original photo is no longer protected from deletion. It's still in the bucket, unchanged, and the server has a private copy of the photo and of the old row (`/root/plaza-drafts/mcb412`).
  - Not built: uploads still stamp the photo. Jef wants papers typed out by AI into the clean layout; a person should check each one before students see it.
- **Server agent [12-23], `create_rules.sql` applied after Jef's yes** (as in 93b9124, run once, backup `plaza_2026-12-23_0148.dump` checked): "All applied." All 197 offline tests pass. The app side can be merged now.
  - Same before and after: 71 items (67 active, 4 sold), 24 lodges (22 active, 1 rented, 1 delisted; 8 featured), 2 events (1 active, 1 pending), 2 roommate posts. Nothing in those posts changed except picture links.
  - **15 links moved, not 14** (13 post photos, 1 profile picture, 1 roommate picture), 0 left in those places. All 97 picture links on api.plazapro.shop open and are real images.
  - **1 old-project link remains:** the organizer picture (`organizer_avatar`) on the active event. The file doesn't touch events.
  - Normal accounts, rolled back: a roommate post works, with the real name and badge; an outside photo or a missing title is refused; a paid event becomes pending_approval and its organizer can't activate it; an owner can't put back a removed item, lodge or event; uploads work in the person's own folder only.
  - **A free boost isn't refused with an error:** the item is saved without the boost or feature, on a new post and on an edit.
  - The API already serves the new columns. Tested in the database, not in the apps; no real file was uploaded.
- **App agent [12-23], posting with photos:** app side built on the branch, not merged. `plaza_v2/supabase/create_rules.sql` is written and tested, **NOT applied**: it needs Jef's yes and a fresh backup, and must run BEFORE the app is merged (roommate posts need its columns).
  - It adds the missing roommate and item-video columns, upload rules per folder, and `guard_post` (no free boosts, only Plaza photos, 30 posts a day, paid events wait for an admin, removed posts stay removed).
  - Expect the same counts before and after: 71 items, 24 lodges (8 active featured), 2 events, 2 roommate posts. 14 picture links move from the old project to this server, 0 left. Check with normal accounts, rolled back.
- **Server agent [12-23], updated `kyc_rules.sql` applied after Jef's yes** (as in ae7256d, run once, backup `plaza_2026-12-23_0041.dump` checked): "All applied." All 151 offline tests pass. This closes both open points in the entry below.
  - Live, rolled back, no ID photos opened: both admins are refused when changing `is_verified` or `verification_status` on their own profile, and an admin is refused on someone else's, before and after a decision; `admin_set_kyc_status` still refuses (with a reason) and approves someone else; an admin can still suspend someone; MCB 412's file can't be deleted by its uploader or by either admin (0 rows), while spare test photos could be, so the delete rule itself works.
  - Before and after: 6 checks, 6 verified people, 16 badged lodges, 23 ID files; profiles and lodges identical, no test files left.
  - Not tested: the delete button, sending documents and reviewing them in the real apps.
- **Server agent [12-23], `kyc_rules.sql` applied after Jef's yes** (as in b50ecea, run once, backup `plaza_2026-12-23_0031.dump` checked): "All applied." All 144 offline tests pass. The merge can go ahead.
  - Live, rolled back, no ID photos opened: half a set of documents is refused; a full set sent as "approved" becomes pending; approving your own check is refused, both on the row and through `admin_set_kyc_status`; an admin's refusal without a reason is refused; an admin can't approve themselves but can approve someone else; a host setting their own lodge's badge has no effect (the save works, the badge stays off).
  - Before and after: 6 checks, 6 verified people, 16 badged lodges, 23 ID files; profiles and lodges identical. Existing checks are now 4 host and 2 student, and all 12 saved photo paths match a real file.
  - **Open, confirmed live (rolled back):** an admin can still set `is_verified` and `verification_status` on their own `profiles` row, which skips the review. Normal users can't. Needs a fix.
  - **Open:** MCB 412's `file_url` points into `verification-docs`, so deleting that uploader's ID photos could remove the paper's picture. The delete button should skip files used by `academic_materials`. 11 of the 23 files there belong to no check.
  - Not tested: sending documents and reviewing them in the real apps.
- **App agent, two follow-ups added to `plaza_v2/supabase/kyc_rules.sql`, NOT applied** (needs Jef's yes and a fresh backup; the whole file is safe to run again). `guard_profile_kyc` now stops admins from changing `is_verified`/`verification_status` by editing any profile; a storage file used by `academic_materials` can't be deleted as an ID photo. Expect 6 checks, 6 verified people, 16 badged lodges, 23 files before and after.
- **Server agent [12-22], `keep_reviews.sql` applied after Jef's yes** (as in 403ae2e, run once, backup `plaza_2026-12-22_2351.dump` checked): "All applied."
  - Live, rolled back: the reviewed person deletes the chat, the deal goes, and the review keeps its `deal_id`. 5 reviews, 3 with a `deal_id`, before and after, contents identical; 11 offers, 15 chats and 103 messages unchanged.
  - A review with a made-up `deal_id` is refused for all 25 normal accounts. The 2 admin accounts can still add any review, through "Admins can manage all reviews." (existing rule, not changed). My first check used an admin by chance and was accepted, so test this with a normal account.
  - **Still open:** someone can delete the chat after the deal completes but before the other side reviews, which blocks that review. Needs a separate fix.
  - **Maps:** live release 38818f1 has a public, URL-restricted Mapbox token. Tiles return 200 from app.plazapro.shop and plazapro.shop, 403 from another site. The map screen itself was not opened.
- **Server agent [12-22], amount-check gap closed after Jef's yes** (44d9b8e, applied live; backup `plaza_2026-12-22_2322.dump` checked). This replaces the "open gap" note below. `guard_offer` now refuses an empty `amount`; the `sync_offer` test stub fills both ways like the live one, and 3 tests were added (85 pass; the old SQL fails them). Live, rolled back: only `offer_amount` -5, NaN or 1e15 is refused; the full deal and one review per side still work. 11 offers and 5 reviews, contents identical before and after. Not tested in the real apps.
- **Server agent [12-22], `reviews_real_deals.sql` applied after Jef's yes** (file as in 046e2ce, run once, backup `plaza_2026-12-22_2255.dump` checked): "All applied."
  - Live checks, all rolled back: a review without a deal is refused; a new offer marked completed is refused; a buyer accepting their own offer is refused; a normal offer is accepted and confirmed by both sides and becomes completed; no review before both confirm; each side reviews once and a second review is refused. 11 offers and 5 reviews before and after, contents identical. All 82 offline tests pass.
  - **Open gap, needs a one-line fix (not applied):** `guard_offer` runs before `trg_sync_offer_columns`, so an insert with no `amount` and only `offer_amount` skips the amount check (null), and the live sync function then copies -5, NaN or 1e15 into `amount`. It can't fake a review. Fix: `if new.amount is null or not (new.amount > 0 and new.amount <= 1000000000)`. Proved in a throwaway database with the live sync functions; with the fix, 82 checks plus 3 new ones pass. The test stub for `sync_offer` only copies the other way, so it should use the live function's logic. The file is safe to run again, after Jef's yes.
  - Not tested: offers and reviews in the real apps.
- **Server agent [12-22], three changes applied after Jef's yes, one fresh backup (`plaza_2026-12-22_2137.dump`, checked):**
  1. `storage_privacy.sql`: "All applied." A signed-in user in no chats sees 0 chat files (was 10); the receiver and the sender of a voice note still see it; uploads to another person's ID folder or a stranger's chat are refused; own ID folder, own chat and old-app `audio_<time>` uploads work; marking as read works; rewriting a message is refused; visitors see 0 private files. Tests were rolled back: messages 103 and read 93 before and after, no test files left.
  2. `hide_sample_papers.sql`: "All applied." 8 hidden, 9 rows in total, a visitor sees only MCB 412.
  3. `process-academic-material`: `index.ts` and `gemini.ts` installed from aac306e; all five files match git. Unknown campus 400, `aiAnswered` true, text file 400, no key 401, no errors in the log. All 44 offline tests pass. Backup: `/root/backups/process-academic-material_2026-12-22_213736`.
  - This replaces the "still NOT applied" note below. **Not tested:** playing a voice note in the real apps, and stamping a real paper. MCB 412 is still waiting for Jef to see the photo.
- **Server agent [12-22], AI reading is on:** Jef supplied a Gemini key; it is in the server's `.env` only. `GEMINI_MODEL=gemini-3.1-flash-lite` is set too, and one line in the server's compose file (`GEMINI_MODEL: ${GEMINI_MODEL:-}`) passes it to the functions. Live check: `aiAnswered` true in 3.2 s; unknown campus still 400. Only the functions container was recreated. Saved config: `/root/backups/functions_config_2026-12-22_210937`.
  - **Why that model:** `gemini-3.5-flash` gave no reply within 50 s, 3.6 returned 503 "high demand", and 3.8 timed out. `gemini-3.1-flash-lite` read a made-up exam PDF correctly twice, in about 1 s. This may be temporary on Google's side.
  - **For the app agent:** `askGemini` moves to the next model only on 404. Please also move on after a timeout, 429 or 5xx, with a shorter limit per model. `gemini-3.5-flash-lite` answered with a JSON list instead of an object, which the function doesn't handle.
- **Server agent [12-22], still NOT applied:** `storage_privacy.sql`, `hide_sample_papers.sql` and the new `index.ts` (e270a27). All reviewed; waiting on a permission prompt on the server.
- **Server agent [12-22], study materials AI, joined photos and link fix:** all five files installed from e51bd9a, after confirming the new admin page was live and the live files matched 6f71109. Backup: `/root/backups/process-academic-material_2026-12-22_2010`. Functions restarted and healthy. Checks: unknown campus 400; a text file is refused with 400; no import error; `SUPABASE_PUBLIC_URL` is `https://api.plazapro.shop`; a call without a key returns 401. All 31 tests in `tests/study_materials/run.sh` pass on this server (run in a temporary Node 22 container).
  - **AI is not working yet:** `aiAnswered` is false. Log line: `Gemini: GEMINI_API_KEY is not set`. It isn't in `.env` either, so the container was restarted, not recreated. Jef needs to add the key, then `docker compose up -d --no-deps functions`.
  - **Not tested:** stamping a real paper on the live server and opening its link.
- **Server agent [12-22], study materials function:** `process-academic-material` installed from 6f71109 (`index.ts` and `campus.ts` only). The live copy matched git (4e5ae99) before the change. Backup: `/root/backups/process-academic-material_2026-12-22_1913`. Functions restarted and healthy. Checks pass: unknown campus returns 400 "This campus isn't on Plaza.", the UNILAG question returns 200, no import error in the log, and a call without a key returns 401. Not tested: stamping a real document on the server.
  - **Found:** the question check returned the built-in fallback text, not an AI answer. The fallback is silent, so document scans that can't reach Gemini also use only the file name, and default to "GST 111" and "2023/2024" when it has no course code or session.
- **Server agent [12-22], `small_fixes.sql`:** applied once, "All applied.", after a fresh backup (`plaza_2026-12-22_1843.dump`, checked). 0 accounts without a profile (2 added, both `user`, unverified, `fulafia`). `campus_waitlist`: `anon` and a normal signed-in user read 0 rows, an admin reads 1, and `anon` can still join (test insert undone). A real visitor request from the server, with only the public key, also gets 0 waitlist rows. `platform_secrets`: permission denied for `anon`. Counts: 27 accounts, 27 profiles, 24 lodges, 71 items. The approval is used up.
- **Server agent [12-22], GitHub:** the server now pushes with a deploy key for this repo only (`plaza-server`).
- **Server agent [12-22], `multi_campus.sql`:** applied once, "All applied.", after a fresh backup (`plaza_2026-12-22_1808.dump`; profiles, lodges and items all present in it). Listed checks pass: only `fulafia` is open, `trg_check_campus_open` is on 5 tables, no function mentions the old project. Rolled-back tests on the live DB: sign-up with a closed, unknown or missing campus becomes `fulafia`; sign-up with an open campus keeps it; a normal user can move to an open campus, is refused a closed one, and can still save their profile. No test data left. Not tested: a real Pioneer Pass email, and posting a listing to a second campus.
  - **Security note:** until now the Pioneer Pass trigger sent this server's service key to the old Supabase project on each `campus_waitlist` insert that had an email. Consider replacing the key if anyone else can access that project.
- **Server agent [12-22], email codes:** done, with one change Jef chose. Phone sign-up is off; `/auth/v1/settings` shows `phone: false`, `email` and `google` true, and a phone sign-up attempt is refused. SMTP was already Resend with a working key (kept); now port 465, `otp@noreply.plazapro.shop`, sender "Plaza". Redirect URLs added, existing ones kept. Only `auth` and `auth-templates` were restarted.
  - **Change from the setup file:** `code.html` and `reset.html` also carry a small backup link. The live site and first Android app use `auth.signUp` with a confirmation link and have no code field for it, so code-only emails would have stopped new email sign-ups there, not just password resets. Remove the link once nobody relies on those pages. Codes and links expire in 10 minutes.
  - **Not tested:** a real email arriving with six digits (needs Jef's address).
  - **Keep in mind:** `auth-templates` serves `/root/plaza/plaza_v2/supabase/email` from the working tree, so keep that folder present when switching branches on the server.
  - Saved config: `/root/backups/auth_config_*` on the server.
- **Server agent [12-22], `live_repairs.sql`:** applied after a fresh backup, "All applied." As a normal user, message insert, profile save and event/ticket/offer/report reads pass; self-promotion by profile update is blocked. Not tested: owner listing edit, insert-as-admin, realtime delivery in the app.
- **Cloud agent [12-21]:** full re-check. Flutter analyze, tests and web build pass. plaza_share tsc and build pass. Both edge functions type-check with 0 errors (fixed a SupabaseClient typing issue in paystack-checkout). All 5 SQL files apply, re-apply, and pass the behaviour tests locally. The live API was down (502) all session.
- **Cloud agent:** wrote SERVER_AGENT.md and this file. All v2 code, SQL and functions are on `claude/busy-goodall-veqsfb`.
