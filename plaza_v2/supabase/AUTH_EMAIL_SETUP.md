# Email codes for sign-up and sign-in (server settings)

The new sign-up asks for an email, sends a 6-digit code, then collects the name and
password. By default Supabase Auth emails a *link*, not a code, so these settings must be
in place **before** the new sign-in pages go live. Approved by Jef on 22 Dec, phone sign-up included. It restarts sign-in for a few seconds.

Checked from outside on 22 Dec: Auth v2.198.0; email and Google are on. The Resend account
shows no sign-in emails from Auth, so check how its SMTP is set today before changing it.

## 1. Look first, and keep a copy
Copy the Supabase `.env` and compose file somewhere safe. Note which `GOTRUE_SMTP_*`,
`GOTRUE_MAILER_*`, `GOTRUE_SITE_URL` and `GOTRUE_URI_ALLOW_LIST` values exist (never paste keys into this repo).

## 2. Serve the templates to Auth
Auth downloads its templates from a URL. Add a small container to the same compose file/network:

```yaml
  auth-templates:
    image: nginx:alpine
    restart: unless-stopped
    volumes:
      - /root/plaza/plaza_v2/supabase/email:/usr/share/nginx/html:ro
```
No public port is needed.

## 3. Settings on the `auth` service
```yaml
      GOTRUE_MAILER_TEMPLATES_CONFIRMATION: http://auth-templates/code.html
      GOTRUE_MAILER_TEMPLATES_MAGIC_LINK: http://auth-templates/code.html
      GOTRUE_MAILER_TEMPLATES_RECOVERY: http://auth-templates/reset.html
      GOTRUE_MAILER_SUBJECTS_CONFIRMATION: "Your Plaza code"
      GOTRUE_MAILER_SUBJECTS_MAGIC_LINK: "Your Plaza code"
      GOTRUE_MAILER_SUBJECTS_RECOVERY: "Reset your Plaza password"
      GOTRUE_MAILER_OTP_LENGTH: "6"
      GOTRUE_MAILER_OTP_EXP: "600"
      GOTRUE_EXTERNAL_PHONE_ENABLED: "false"
```
The last line turns off phone sign-up, which today accepts any number unchecked. No account uses it.
If the compose file reads it from `.env` (`ENABLE_PHONE_SIGNUP`), change it there instead.
Sending, through Resend (domain `noreply.plazapro.shop` is verified):
```
SMTP_HOST=smtp.resend.com   SMTP_PORT=465   SMTP_USER=resend
SMTP_PASS=<a Resend key with sending access>
SMTP_ADMIN_EMAIL=otp@noreply.plazapro.shop   SMTP_SENDER_NAME=Plaza
```
Where people may be sent back to after Google. Add these, keep what is there:
`https://app.plazapro.shop`, `https://app.plazapro.shop/**`, `io.supabase.plazapro://login-callback/`

Recreate only `auth` and `auth-templates` (`docker compose up -d auth-templates auth`).

**Effect on the first Android app:** its password-reset email will also carry a code instead of a link.

## 4. Check
- From the auth container's network, `http://auth-templates/code.html` returns the template.
- With Jef's own address: ask for a code. The email shows six digits, not a link.
- `docker logs` for auth shows no template or SMTP error.

- `/auth/v1/settings` shows `phone: false`, with `email` and `google` still true.

## 5. If it goes wrong
Put back the saved `.env` and compose file, then `docker compose up -d auth`. No data is changed by any step here.
