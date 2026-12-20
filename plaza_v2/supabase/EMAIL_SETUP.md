# Plaza email: status and fixes (checked 2026-12-20 via the Resend API)

## 1. All three sending domains are failing verification
While a domain is "failed", Resend rejects sends from it, so welcome, ticket,
KYC and deal-receipt emails are not going out. The only delivered email in the
account's recent history is one admin OTP from 2026-11-29.

Add or fix these records at the DNS host for **plazapro.shop**. The names are
relative to plazapro.shop. If the DNS host is Cloudflare, set CNAMEs to
**DNS only (grey cloud)**, not proxied.

### notifications.plazapro.shop (alerts@, used by most templates)
| Type | Name | Value | Status |
|---|---|---|---|
| TXT | `resend._domainkey.notifications` | `p=MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQCl6hvxQ4pZJWQaWokLomm5CN1cx/IACltA6qNJGaMhnMBBQOX2fIPWvItHBbdjXZ2E4jFnsnbCnM9og6uEBXVEMFZGP/etJsp4Sdg+ZCLnOdiDxUx6kn6IakHaDnkmH3wiP4bttQXN5P9wmReplQIhl7PNwahSSAvDKZFtsRggkQIDAQAB` | failed |
| MX (prio 10) | `send.notifications` | `feedback-smtp.eu-west-1.amazonses.com` | failed |
| TXT | `send.notifications` | `v=spf1 include:amazonses.com ~all` | failed |
| CNAME | `mail.notifications` | `send.forge.rmta.net` | verified |

### customer.plazapro.shop (event tickets, deal receipts)
| Type | Name | Value | Status |
|---|---|---|---|
| TXT | `resend._domainkey.customer` | `p=MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQDPO6YcWQdD3ADWT42GJCK/+0OjMoP+9Ii19eSSxlCRnVgpd27kQNerCgtdNsbauRh8FyUNuKNKm7oRBH/BvW0H374zUDfRrlgs48vqI1fkWOZUCPXYLKd473qzjLz85n97W6CcqUZP0bL6eq3L9gdZH1i72Yh/YQEBpx2L55QPvQIDAQAB` | failed |
| MX (prio 10) | `send.customer` | `feedback-smtp.eu-west-1.amazonses.com` | failed |
| TXT | `send.customer` | `v=spf1 include:amazonses.com ~all` | failed |
| CNAME | `mail.customer` | `send.forge.rmta.net` | failed |

### noreply.plazapro.shop (OTP, security)
| Type | Name | Value | Status |
|---|---|---|---|
| TXT | `resend._domainkey.noreply` | `p=MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQDKwgmBrAZXRZxXnHfKrFtl9RVFd426Fd+AUZeFgjOqo5c69CP2fybW1Yl/Z4ojee+1X4qGK33fkG1CE4TUOd8FDxzk6c3+us2b8ThUiMPgroTAU/b4d1T9LaUdvhjqWhNlGRGP/u1dNo3jqwOHX+wwygQfeb1wU/WQGlSQz312yQIDAQAB` | failed |
| CNAME | `rsend.noreply` | `rsend-euw1.forge.rmta.net` | failed |
| CNAME | `send.noreply` | `send.forge.rmta.net` | verified |

After adding them, click **Verify** in the Resend dashboard for each domain.
Propagation usually takes minutes but can take up to 48h.

Also recommended: a DMARC record on the root, `TXT _dmarc` → `v=DMARC1; p=none; rua=mailto:<your inbox>`.

## 2. Rotate the Resend API key
Until now `build.sh` passed `RESEND_API_KEY` (and `TERMII_API_KEY`) into
`flutter build web` as `--dart-define`. Those values are compiled into the
public JavaScript bundle even though no client code used them. Both lines are
now removed. Any web build deployed from the old script still exposes the keys,
so:
1. In Resend, create a new key with **Sending access** only, and delete the old
   "Plaza Campus Super-App" key.
2. Set the new key only as the edge-function secret `RESEND_API_KEY` on the server.
3. Rotate the Termii key the same way.
4. Rebuild and redeploy the web app with the new build.sh.

The unused "Onboarding" key has never been used and can be deleted.

## 3. Ticket confirmation emails (apply `event_ticket_email_trigger.sql`)
Before this, no ticket emails were sent: v1's client-side call ran only after
a direct insert, which RLS now blocks, and the Paystack webhook never sent one.
The trigger emails every new ticket through `send-email` (template
`event_ticket`), covering both free RSVPs and paid tickets.
