#!/usr/bin/env bash
# Build a fresh database from the migrations and run every SQL test.
# Needs psql and a Postgres 16 server. Connection from PG* env vars.
set -euo pipefail
cd "$(dirname "$0")/.."
DB="${POOLR_TEST_DB:-poolr_test}"
psql -v ON_ERROR_STOP=1 -q -d postgres -c "drop database if exists $DB" -c "create database $DB" \
  -c "alter database $DB set search_path = \"\$user\", public, extensions"
run() { psql -v ON_ERROR_STOP=1 -q -X -d "$DB" -f "$1" >/dev/null; }
run supabase/tests/shim.sql
for f in supabase/migrations/*.sql; do echo "migrate  $f"; run "$f"; done
status=0
for f in supabase/tests/[0-9]*.sql "$@"; do
  [ -e "$f" ] || continue
  # pgTAP prints "not ok" without failing psql, so check the output too.
  if psql -v ON_ERROR_STOP=1 -q -X -d "$DB" -f "$f" >/tmp/poolr-test.out 2>&1 \
     && ! grep -qE '^ *not ok|Looks like you (failed|planned)' /tmp/poolr-test.out; then echo "pass     $f"
  else echo "FAIL     $f"; cat /tmp/poolr-test.out; status=1; fi
done
exit $status
