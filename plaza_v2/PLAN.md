# Plaza plan, from 24 December 2026

Jef asked on 24 December to plan for all 29 areas except 21 (buyer protection). Numbers match that list.
Nothing here is an approval. Database changes, function installs, merges, releases, emails and spending each need Jef's yes.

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
