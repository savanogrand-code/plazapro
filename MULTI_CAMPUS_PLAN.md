# Plan: Plaza beyond one campus

Jef's decisions (22 Dec 2026): campuses first; people who aren't students can use everything too.
Step 1 (neutral wording) is live. Step 2 is written and tested on a copy (`plaza_v2/supabase/multi_campus.sql`),
waiting for Jef's yes to run it live. Step 3 (campus question, switcher, settings, campus requests) is built on the
branch. Publish it only after step 2 is live, or people will see all ten schools as open. Steps 4 and 5 are not started.

**Gist.** Plaza stays the brand and FULAFIA becomes the first community, not part of the name.
Most of the groundwork exists: the live database already has a `campuses` table and a
`campus_id` on people, listings, items, roommate posts and events. The main job is the app,
which has FULAFIA fixed in its code, plus wording on the site, emails and link previews.
Existing people and listings already belong to FULAFIA, so nothing has to be moved.

## What the live database has today
- `campuses`: 10 schools (name, short name, city, state, map position, email domain, meet-up spots).
  **All 10 are marked active**, though only FULAFIA has people and listings.
- `campus_id`, defaulting to `fulafia`: all 23 profiles, 24 lodges, 71 market items and 2 roommate posts have it.
- New accounts are always given `fulafia` by the `handle_new_user` function.

## Where FULAFIA/Lafia is hard-coded
| Area | Where | Change |
|---|---|---|
| New app: data | `env.dart` (`campusId`, map position), used by the lodge, market, roommate and event queries, distance and map | Read from the person's chosen campus |
| New app: words | welcome screen, profile, settings, roommates, verification ("FULAFIA ID"), event venue, map label | Use the campus short name, or neutral words |
| Search and link previews | `plaza_v2/web/index.html`, `plaza_share` (home, layout, lodge page, preview image) | Neutral Plaza wording; item pages name their own campus |
| Landing site | `landing/` index and preview (about 20 mentions each), contact, countdown, showcase | Rewrite around "your campus", with FULAFIA as "live now" |
| Legal pages | `landing/privacy.html`, `terms.html` | Review by hand: the business's own address stays |
| Emails and SMS | `send-email`, `send-sms`, `broadcast-launch`, `admin-auth-otp` | Use the campus name; the SMS wording may need Termii's approval |
| Payments | `paystack-checkout` falls back to `fulafia` | Take the campus from the event |
| Study materials | `process-academic-material` (default, AI prompt, PDF watermark) | Use the material's campus |
| First app and admin panel | about 30 files in `lib/` | Admin: add a campus filter. First app: leave, it is being replaced |

## Database changes
1. No new campus field. Keep `campus_id` as the one link.
2. Mark the nine schools that aren't open as inactive, so nobody signs up to an empty campus.
3. `handle_new_user`: use the campus chosen at sign-up, if it is active; otherwise `fulafia`.
   People and posts can only use an open campus; staff can prepare a closed one.
4. City needs no field on people or listings: each campus already has one.
5. Keep the `fulafia` default until every app version sends a campus, then remove it.

## How it works for people
- **Sign-up:** "Which campus are you at or near?" on the last step, after the email code. Google users get the same question once.
- **Visitors:** see FULAFIA first, with a campus switcher at the top; the choice is remembered on the device.
- **Existing people:** stay on FULAFIA and can change it in settings.
- **Posting:** a new listing takes the poster's campus.
- **Campus not listed:** "Request your campus", saved to the existing `campus_requests` table.

## Order
1. Neutral wording on the app, landing page, link previews and emails. Low risk; helps straight away.
2. Database changes 2 and 3, tested on a copy, then live after a backup and Jef's yes.
3. The app reads the chosen campus; add the sign-up question and the switcher. This builds on the
   new sign-up pages, so email codes should be live first.
4. Admin panel: filter by campus, open and close campuses.
5. Open the second campus once someone there can bring in the first listings.

## Left for later in step 1
- Study-materials function (AI prompt, PDF watermark): depends on the material's campus, so it goes with step 3.
- Terms say Plaza is "primarily for registered students": needs Jef's review, as it is a legal page.

## Decisions for Jef
- May people browse other campuses? Recommended: yes, one at a time.
- Which campus is second?
