#!/bin/sh
# fnox opens its audit log append-only and never truncates it. Rotate it weekly;
# keep 90 days of compressed archives. The log records secret names and
# commands, never values.
set -eu

log="$(fnox audit --path)"
[ -f "$log" ] || exit 0

dir="$(dirname "$log")"
archive="$dir/audit-$(date +%Y%m%dT%H%M%S).log"

mv "$log" "$archive"
gzip -f "$archive"
find "$dir" -name 'audit-*.log.gz' -mtime +90 -delete
