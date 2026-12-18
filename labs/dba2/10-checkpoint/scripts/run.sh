#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_10_checkpoint"
trap 'on_lab_error $LINENO' ERR

ensure_lab_primary
PORT="${LAB_PRIMARY_PORT}"
psql_port "${PORT}" postgres -c "ALTER SYSTEM SET checkpoint_timeout = '30s';" >/dev/null
psql_port "${PORT}" postgres -c "ALTER SYSTEM SET min_wal_size = '32MB';" >/dev/null
psql_port "${PORT}" postgres -c "ALTER SYSTEM SET max_wal_size = '32MB';" >/dev/null
psql_port "${PORT}" postgres -c "SELECT pg_reload_conf();" >/dev/null
timeout="$(psql_port_at "${PORT}" postgres "SHOW checkpoint_timeout")"
assert_eq "${timeout}" "30s" "checkpoint_timeout"
maxwal="$(psql_port_at "${PORT}" postgres "SHOW max_wal_size")"
assert_eq "${maxwal}" "32MB" "max_wal_size"

psql_port "${PORT}" postgres -c "DROP DATABASE IF EXISTS lab_pgbench;" >/dev/null || true
psql_port "${PORT}" postgres -c "CREATE DATABASE lab_pgbench;" >/dev/null
sudo -u "${PG_USER}" -H "${PG_BIN}/pgbench" -h "${LAB_SOCK}" -p "${PORT}" -i -s 1 lab_pgbench >/dev/null
psql_port "${PORT}" postgres -c "SELECT pg_stat_reset_shared('bgwriter');" >/dev/null
start_lsn="$(psql_port_at "${PORT}" postgres "SELECT pg_current_wal_insert_lsn()")"
sudo -u "${PG_USER}" -H "${PG_BIN}/pgbench" -h "${LAB_SOCK}" -p "${PORT}" -T 15 -R 50 lab_pgbench >/tmp/lab-pgbench.out 2>&1
end_lsn="$(psql_port_at "${PORT}" postgres "SELECT pg_current_wal_insert_lsn()")"
wal="$(psql_port_at "${PORT}" postgres "SELECT '${end_lsn}'::pg_lsn - '${start_lsn}'::pg_lsn")"
timed="$(psql_port_at "${PORT}" postgres "SELECT checkpoints_timed FROM pg_stat_bgwriter")"
req="$(psql_port_at "${PORT}" postgres "SELECT checkpoints_req FROM pg_stat_bgwriter")"
if [ "${wal}" -le 0 ]; then
    echo "ERROR: pgbench generated no WAL." >&2
    exit 1
fi
echo "OK: 15s pgbench generated ${wal} WAL bytes; checkpoints_timed=${timed} checkpoints_req=${req}."

psql_port "${PORT}" postgres -c "ALTER SYSTEM RESET checkpoint_timeout;" >/dev/null
psql_port "${PORT}" postgres -c "ALTER SYSTEM RESET min_wal_size;" >/dev/null
psql_port "${PORT}" postgres -c "ALTER SYSTEM RESET max_wal_size;" >/dev/null
psql_port "${PORT}" postgres -c "SELECT pg_reload_conf();" >/dev/null
psql_port "${PORT}" postgres -c "DROP DATABASE lab_pgbench;" >/dev/null
passed
