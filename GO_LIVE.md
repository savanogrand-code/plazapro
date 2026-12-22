# Putting the new Plaza web live

Do the steps in order. Step 1 is urgent and does not depend on the others.

## 1. Repair the live database (server, about 1 minute)
On the server, in the repo folder, on branch `claude/busy-goodall-veqsfb`:

    git pull
    bash /root/<your backup script>          # fresh backup first
    cd plaza_v2/supabase && bash apply_v2.sh live_repairs.sql

It runs in one transaction: if anything fails, nothing changes. It fixes:
- sending chat messages, saving a profile, submitting and approving verification (all fail today)
- reading events, tickets, offers and reports, and editing a listing (all fail today)
- a hole that lets any signed-in user make themselves an administrator
- live chat updates (new messages showed only after a reload)

Check: `select column_name from information_schema.columns where table_name='profiles' and column_name='notifications_enabled';` returns one row.

## 2. Try the preview (phone, 10 minutes)
Every push builds a private preview: Vercel > plazapro > Deployments > latest "Preview" for this branch > Visit.
No Supabase settings are needed in Vercel (the public ones are built in; Settings > Environment
Variables can override them). `MAPBOX_TOKEN` is needed for maps; allow `app.plazapro.shop` on that token.

With two real accounts on two phones:
- [ ] look around signed out, open a lodge and an item
- [ ] sign in from an item: you come back to the same item
- [ ] send a message: it shows on the other phone without reloading
- [ ] edit your profile and save
- [ ] "Get the app" downloads the APK

## 3. Go live
Merge `claude/busy-goodall-veqsfb` into `main`. Vercel then publishes by itself in about 5 minutes:
- app.plazapro.shop: new web (browse, search, save, chat)
- admin.plazapro.shop: same admin console, repaired
- plazapro.shop: same landing page

The merge also re-sends the edge functions to the server if the VPS secrets are set in GitHub (same versions as
already deployed) and restarts them.

Then check: open app.plazapro.shop, sign in, send a message; open admin.plazapro.shop and view Users.

## 4. Android app
The downloadable APK is the old app from 26 November. It can't load chat lists or fresh profiles since private
columns were hidden. Build a new one after the merge: GitHub > Actions > "Build Plaza Android Release APK" > Run.
It uploads itself to the download link.

**Signing:** unless a keystore is set, that workflow makes a new random signing key on each build. Android then
refuses to install over the old app, and people must uninstall first. Create one permanent keystore before wide release.

## If something is wrong
Vercel > Deployments > the previous Production deployment > "Instant Rollback". It takes seconds and does not touch
data. Leave the step 1 repair in place; the old web needs it too.

## What the web no longer does
Posting, payments, events, tickets, verification, food, study materials and services. Visitors to those pages are
pointed to the Android app. iPhone users have no app yet, so they can only browse and chat.
