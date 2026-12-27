# Plaza plan, from 24 December 2026

Jef asked on 24 December to plan for all 29 areas except 21 (buyer protection). Numbers match that list.
Nothing here is an approval. Database changes, function installs, merges, releases, emails and spending each need Jef's yes.

## The 12 upgrades, planned 27 December 2026
Jef asked to plan these on 27 December. They replace stages 3 and 4 below where they overlap (old numbers in brackets).
Being planned is not approval to run SQL, merge, release or change a fee.

What the live database said that day: 27 people, 4 signed in and nobody wrote a chat in the last 14 days, 89 active lodges and items from 8 people, no phone registered for alerts, 1 upcoming event.

### Batch A. Quick ones, no database change
Built on the branch on 27 December (9 and 11). 12 is a setting Jef changes in admin.
| # | Work | How | Done when |
|---|---|---|---|
| 12 | Free events and services for now | Only the Rules page in admin: fee 0, which is different from empty (empty closes posting). Services is also on "soon" and must be opened. Both stay for verified people, with approval as set | A verified person posts an event without paying |
| 9 | Videos on market items | The housing video field on the item form. `video_url` and its rules exist | An item shows Watch video |
| 11 | Share pages like the new Home | Real logo, colours, cards, "more like this", big Open in Plaza. Same addresses | Old "Plaza." wordmark is gone; pages stay as fast |

### Batch B. Chats and admin: `chats.sql`
Built on the branch on 27 December. `chats.sql` runs before the merge. Videos are on the post page; the Queue has none because lodges and items don't wait there.
| # | Work | How | Done when |
|---|---|---|---|
| 1a | Unread counts | One function gives the count per chat of the person asking; badge on the Chats tab and each row; live updates | Opening a chat clears it everywhere |
| 1b | Reply to one message | `messages.reply_to`, only to a message in the same chat. Swipe or hold to reply; the quote jumps to the original | Older apps still show the message as normal text |
| 1c | Record voice notes | Hold or tap to record, up to 2 minutes, listen before sending. Private `chat-media` bucket, as now. Needs the microphone permission on Android (the web app already allows it), and a sound format that both iPhone and Android play | A note recorded on each phone type plays on the other |
| 10 | Lodge and item videos in admin | `console_post` also returns the video; player on the post page and in the Queue | Staff can watch before approving |

### Batch C. Reasons to come back: `come_back.sql`

**2 and 3 are built and tested on the branch (27 Dec). They wait for Jef's yes to run `come_back.sql` and merge. 4 is not started.**
| # | Work | How | Done when |
|---|---|---|---|
| 2 (11) | Wanted posts | New table: what, section, area, most they'll pay. Free, 3 open per person, closes after 30 days. On Home and in search. "I have this" opens a chat with one of the seller's posts. Same block, report, suspend and campus rules as other posts; admin can see and remove them | A seller answers one with their own post |
| 3 (12) | Saved searches | "Tell me when one is posted" on any search. Up to 10 a person. Uses the search functions of `stage2.sql`. At most one alert a day each; never the person's own posts or blocked people | A matching post sends one alert |
| 4 (19) | "Is it sold?", "Did you buy it?" | Owners get the old-post question (built, starts with the nightly job). After an accepted offer the buyer is asked too; when both say yes the item is marked sold and both can review | A deal closes and gets a review without help |

### Batch D. Trust and growth: `growth.sql`
| # | Work | How | Done when |
|---|---|---|---|
| 6 (18) | Reply time | Median time to first reply in 90 days, counted on the server, shown only after 5 chats | Never shown on a guess |
| 8 | Seller page | Views (one per person a day, not the owner's), saves, chats and WhatsApp taps per post, before and after a boost | Numbers match a hand count |
| 7 (13) | Invite links | Reward: one free 3-day boost when the friend verifies and gets a post approved. At most 5 a month, never for the same person or phone twice | Admin shows who brought whom |
| 5 | WhatsApp code check | sent.dm from a server function: 6 digits, 10 minutes, few tries, limits per person and number. Then a "Number checked" sign | A wrong or old code never passes |

### Order and releases
1. Test file of 2.0.1 as it is now, on real phones: proves alerts, which 3 and 4 need. Needs `FCM_SERVICE_ACCOUNT` on the server.
2. Batch A, then B. They go into 2.0.1 before it's signed, so people update once.
3. Sign and release 2.0.1, then start the nightly job.
4. Batch C, then D, as Android 2.1. The web app gets each batch as soon as it's merged.

Each batch: built and tested on the branch, SQL with its own tests, then Jef's yes for the database, the merge and any function install.

### Jef decides or does
- Fee 0 for events and services, and until when (suggested: about 200 weekly users).
- The invite reward (suggested above).
- A sent.dm account, and its cost per message, before 5 starts. The key goes on the server only.
- The Firebase key on the server, before any alert can work.

## Stage 1. Make what we have work
| # | Work | Done when |
|---|---|---|
| 1 | Install `app_201.sql`, `send-push`, `clean-files`; set `FCM_SERVICE_ACCOUNT` from `plaza-base` | A real alert reaches Jef's phone |
| 4 | Set the service fee to the ₦500 Jef chose (live value is 1,000) | Admin and app both show ₦500 |
| 5 | Jef pays ₦100 for real, then a refund or failure is tried | Payment completes and shows in admin Money |
| 6 | Nightly copy of the database off the server, encrypted; signing key and password in a second place | A copy is restored on a test database and opens |
| 7 | Find what asks the API for its full function list every few seconds; point it at a light address | The query count stops climbing |
| 23 | All four staff turn on the second step | Team page shows it for each |
| 29 | Move the browser tests into the project, run on every change | A broken screen turns the check red |

## Stage 2. Android 2.0.1: find it, ask about it, agree on it
Built on the branch on 24 Dec 2026, with 29 from stage 1. Still to do: put `stage2.sql` live, merge, update the share site, test on real phones, sign and release.

| # | Work | Done when |
|---|---|---|
| 3 | Load more posts while scrolling, in every section | All live posts can be reached from "All" |
| 14 | Search titles, descriptions and areas, forgiving small spelling mistakes | "frige" finds a fridge |
| 15 | Filters: price range, area, condition, room type | Filters stay when you come back from a post |
| 16 | Send photos in chat, private to the two people | Works on slow data; a failed one can be retried |
| 17 | Send an offer, accept or refuse it; suggest a meeting place | An accepted offer shows for both people |
| 20 | Phone number shared only when its owner taps "Share my number" | Opening a chat no longer reveals it |
| 22 | A verified student can apply again as a host, keeping the badge | Admin gets the new application |
| 24 | Events close themselves after they end | No past event is still active |
| 27 | `robots.txt`, a sitemap of live posts, proper page titles for lodges | Google Search Console accepts the sitemap |
| 2 | Test on real phones, sign, release | People on 2.0.0 are asked to update and can |

## Stage 3. Fill the campus (same week as the release)
| # | Work | Done when |
|---|---|---|
| 8 | Owners answer "Still available?"; sold things go | Every live post was confirmed or added in the last 30 days |
| 9 | About 20 real sellers and 10 hosts at FULafia, met in person | 100 fresh posts from at least 25 people |
| 10 | One email to registered people about the new app | 15 of the current 27 people have signed in |
| 13 | A personal invite link for WhatsApp, with the reward Jef picks | Admin shows who brought whom |

## Stage 4. Android 2.1: reasons to come back
| # | Work | Done when |
|---|---|---|
| 11 | Wanted posts, free, closing after 30 days | Sellers can answer one with their own post |
| 12 | Saved searches with an alert for new matches, at most one a day each | A matching post sends one alert |
| 18 | "Usually replies in an hour", shown after 5 chats | It never shows on a guess |
| 19 | Both people asked for a review after a sale | Half of finished deals get one |

## Stage 5. Reach further
| # | Work | Done when |
|---|---|---|
| 25 | Google Play version, without the built-in updater | Plaza installs from Play |
| 26 | iPhone: alerts from the website once it's added to the Home Screen; a real app later | An iPhone gets an alert |
| 28 | Lighter first visit to the web app | First visit under 700 KB of code, or the main pages rebuilt as light web pages |

## Left out
21, buyer protection: not planned, by Jef's choice. The advice to see things in person before paying stays.

## Order that can't change
- 1 before 2: the 2.0.1 app needs the new server functions.
- The nightly job starts only after 2.0.1 is out, because it asks about every old post on its first run.
- 5 before any fee is charged to anyone.
- 2 before 8: owners answer inside the new app.
- 1 before 12: saved searches are useless without alerts.
