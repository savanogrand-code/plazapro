# Sections: what is open, who can post, what posting costs

Each step needs Jef's own yes. Do them in this order.

1. **Database.** Take a fresh backup, then as `supabase_admin` in `/root/plaza` run `plaza_v2/supabase/section_rules.sql` once with `ON_ERROR_STOP=1`.
   Needs `create_rules.sql` and `kyc_rules.sql` first (both are live). Safe to run again: settings are kept.
2. **Payment function.** Install `supabase/functions/paystack-checkout/index.ts` from the same commit.
   Until this is done no one can pay a posting fee, so set no fee before it.
3. **Website and admin.** Merge into `main`. The admin page is **Sections**.
4. **Jef sets the posting fee** for Events and Services on that page. Until then nobody can post there.
5. **Android.** Posting events and services, paying for them and registering a kitchen need a new release.

What changes at step 1:
- Housing: only verified hosts can post. Market and roommates: everyone. Posts already up stay up.
- Events and services: closed for new posts until step 4. The old Android app can't post them at all, because it can't pay.
- Food: "Coming soon". The three kitchens without an owner are hidden and wait on the Sections page.
- Nobody can edit another person's kitchen or menu any more. Before this, any signed-in person could.

Check after step 1 (read only):
`select section, status, who_post, approval, fee from sections where campus_id = 'fulafia';` gives six rows.
`select name, status from kitchen_chefs;` gives three rows, all `pending_approval`.

Refunds: a rejected paid post, or a payment marked `extra` in `posting_fees`, is refunded by hand in Paystack.

Tests: `bash plaza_v2/supabase/tests/run.sh` and `bash plaza_v2/supabase/tests/posting_fee/run.sh`.
