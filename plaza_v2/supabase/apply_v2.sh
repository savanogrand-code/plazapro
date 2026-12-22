#!/usr/bin/env bash
# Apply Plaza v2 SQL on the self-hosted Supabase, as supabase_admin.
# Run on the Contabo server from this folder:  bash apply_v2.sh
# Each file runs in its own transaction and stops on the first error.
set -euo pipefail
DB=$(docker ps --format '{{.Names}}' | grep -E 'supabase[-_]db|^db$' | head -1)
[ -n "$DB" ] || { echo "Supabase db container not found (docker ps)"; exit 1; }
for f in ${@:-claim_free_event_ticket.sql event_ticket_email_trigger.sql notifications.sql push.sql}; do
  echo "== $f"
  docker exec -i "$DB" psql -v ON_ERROR_STOP=1 -U supabase_admin -d postgres --single-transaction < "$f"
done
echo "All applied."
