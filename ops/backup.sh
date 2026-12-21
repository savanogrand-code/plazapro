#!/usr/bin/env bash
# Nightly Plaza DB backup. Install: crontab -e → 15 2 * * * bash /path/to/plazapro/ops/backup.sh
set -euo pipefail
DIR="$HOME/backups"; mkdir -p "$DIR"
DB=$(docker ps --format '{{.Names}}' | grep -E 'supabase[-_]db|^db$' | head -1)
F="$DIR/plaza_$(date +%F_%H%M).dump"
docker exec "$DB" pg_dump -U supabase_admin -d postgres -Fc --schema=public --schema=auth --schema=storage > "$F"
[ -s "$F" ] || { echo "backup empty!" >&2; exit 1; }
find "$DIR" -name 'plaza_*.dump' -mtime +14 -delete
# Copy off the server too (uncomment and configure one):
# rclone copy "$F" remote:plaza-backups/
# scp "$F" backup@other-host:plaza-backups/
echo "ok $F"
