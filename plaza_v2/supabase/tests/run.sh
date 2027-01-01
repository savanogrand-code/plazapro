#!/usr/bin/env bash
# Runs the v2 SQL against a throwaway local Postgres with stubbed Supabase bits
# (auth.uid, pg_net, roles), then the behaviour checks. Needs postgresql installed.
#   bash plaza_v2/supabase/tests/run.sh
set -euo pipefail
cd "$(dirname "$0")/.."
P=$(mktemp -d); chown postgres "$P" 2>/dev/null || true
BIN=$(ls -d /usr/lib/postgresql/*/bin | tail -1)
run() { if [ "$(id -u)" = 0 ]; then su postgres -c "$*"; else bash -c "$*"; fi; }
run "$BIN/initdb -D $P/d -A trust >/dev/null && $BIN/pg_ctl -D $P/d -o '-p 5499 -k /tmp' -l $P/log start >/dev/null"
trap 'run "$BIN/pg_ctl -D $P/d stop >/dev/null"' EXIT
PSQL="psql -q -h /tmp -p 5499 -U postgres"
$PSQL -c "create database plaza"
$PSQL -d plaza -v ON_ERROR_STOP=1 -f tests/stub_schema.sql
for f in claim_free_event_ticket.sql event_ticket_email_trigger.sql notifications.sql push.sql privacy_policies.sql live_repairs.sql; do
  $PSQL -d plaza -v ON_ERROR_STOP=1 --single-transaction -f "$f" 2>/dev/null && echo "applied $f"
done
$PSQL -d plaza -f tests/behaviour.sql 2>&1 | grep -E "^---|=|->|ERROR|got:|notif"

echo "=== multi_campus.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -f tests/multi_campus_stub.sql
$PSQL -d plaza -v ON_ERROR_STOP=1 --single-transaction -f multi_campus.sql 2>/dev/null
$PSQL -d plaza -f tests/multi_campus.sql 2>&1
$PSQL -d plaza -v ON_ERROR_STOP=1 --single-transaction -f multi_campus.sql 2>/dev/null
$PSQL -d plaza -Atc "select case when is_active then 'ok   ' else 'FAIL ' end || 'a second run leaves an open, still empty campus open' from campuses where id = 'ui'"

echo "=== small_fixes.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/small_fixes.sql 2>&1 | grep -v NOTICE

echo "=== hide_sample_papers.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/hide_sample_papers.sql 2>&1 | grep -v NOTICE

echo "=== storage_privacy.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/storage_privacy.sql 2>&1 | grep -v NOTICE

echo "=== reviews_real_deals.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/reviews_real_deals.sql 2>&1 | grep -v NOTICE

echo "=== keep_reviews.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/keep_reviews.sql 2>&1 | grep -v NOTICE

echo "=== kyc_rules.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/kyc_rules.sql 2>&1 | grep -v NOTICE

echo "=== create_rules.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/create_rules.sql 2>&1 | grep -v NOTICE || true # its last check ends in an error on purpose

echo "=== paper_approval.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/paper_approval.sql 2>&1 | grep -v NOTICE

echo "=== section_rules.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/section_rules.sql 2>&1 | grep -v NOTICE

echo "=== door_rules.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/door_rules.sql 2>&1 | grep -v NOTICE

echo "=== paid_rules.sql and fix_lost_dish.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/paid_rules.sql 2>&1 | grep -v NOTICE

echo "=== reports.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/reports.sql 2>&1 | grep -v NOTICE

echo "=== admin_console.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/admin_console.sql 2>&1 | grep -v NOTICE

echo "=== app_201.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/app_201.sql 2>&1 | grep -v NOTICE

echo "=== stage2.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/stage2.sql 2>&1 | grep -v NOTICE

echo "=== shop.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/shop.sql 2>&1 | grep -v NOTICE

echo "=== chats.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/chats.sql 2>&1 | grep -v NOTICE

echo "=== come_back.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/come_back.sql 2>&1 | grep -v NOTICE

echo "=== close_waitlist.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/close_waitlist.sql 2>&1 | grep -v NOTICE

echo "=== launch_sections.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/launch_sections.sql 2>&1 | grep -v NOTICE

echo "=== moving_out.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/moving_out.sql 2>&1 | grep -v NOTICE
echo "=== leaving_season.sql"
$PSQL -d plaza -v ON_ERROR_STOP=1 -At -f tests/leaving_season.sql 2>&1 | grep -v NOTICE
