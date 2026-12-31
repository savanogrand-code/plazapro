-- The launch waitlist is over: sign-ups happen in the app now. Nothing new goes in, and it sends no emails.
-- The people already on it stay, and admins can still read them. Safe to run twice.

drop trigger if exists trg_waitlist_pioneer_email on public.campus_waitlist;
drop function if exists public.notify_waitlist_pioneer_email();

drop policy if exists "Allow public insert into campus_waitlist" on public.campus_waitlist;
drop policy if exists "Allow public anonymous waitlist submissions" on public.waitlist_entries;
revoke insert, update, delete, truncate, references, trigger on public.campus_waitlist, public.waitlist_entries from public, anon, authenticated;

-- Its counter was for the old launch page, and added people who never signed up
drop function if exists public.get_waitlist_metrics();
