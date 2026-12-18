#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_15_physical_overview"
trap 'on_lab_error $LINENO' ERR

ensure_lab_primary
destroy_lab_standby "standby"
psql_port "${LAB_PRIMARY_PORT}" postgres -c "SELECT pg_drop_replication_slot(slot_name) FROM pg_replication_slots WHERE slot_name = 'lab_p15';" >/dev/null || true
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_basebackup" -d "$(lab_conninfo "${LAB_PRIMARY_PORT}" lab_p15)" \
    --checkpoint=fast -R --create-slot --slot=lab_p15 --pgdata="${LAB_ROOT}/standby"
sudo -u "${PG_USER}" tee -a "${LAB_ROOT}/standby/postgresql.auto.conf" >/dev/null <<EOF
port = ${LAB_STANDBY_PORT}
unix_socket_directories = '${LAB_SOCK}'
EOF
start_lab_postmaster "${LAB_ROOT}/standby"

level="$(psql_port_at "${LAB_PRIMARY_PORT}" postgres "SHOW wal_level")"
case "${level}" in
    replica|logical) echo "OK: wal_level=${level}." ;;
    *) echo "ERROR: wal_level=${level}." >&2; exit 1 ;;
esac
psql_port "${LAB_PRIMARY_PORT}" postgres -c "ALTER SYSTEM SET synchronous_standby_names = 'lab_p15';" >/dev/null
psql_port "${LAB_PRIMARY_PORT}" postgres -c "SELECT pg_reload_conf();" >/dev/null
sleep 1
sync="$(psql_port_at "${LAB_PRIMARY_PORT}" postgres "SELECT sync_state FROM pg_stat_replication WHERE application_name = 'lab_p15'")"
assert_eq "${sync}" "sync" "standby became synchronous"
psql_port "${LAB_PRIMARY_PORT}" postgres -c "DROP TABLE IF EXISTS lab_p15; CREATE TABLE lab_p15(n int);" >/dev/null

stop_lab_postmaster "${LAB_ROOT}/standby"
set +e
timeout 5s sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -v ON_ERROR_STOP=1 \
    -h "${LAB_SOCK}" -p "${LAB_PRIMARY_PORT}" -d postgres \
    -c "INSERT INTO lab_p15 VALUES (1);" >/tmp/lab-p15.out 2>&1
rc=$?
set -e
if [ "${rc}" -eq 0 ]; then
    echo "ERROR: commit completed with the synchronous standby down." >&2
    exit 1
fi
echo "OK: commit blocked with the synchronous standby down (rc=${rc})."
psql_port "${LAB_PRIMARY_PORT}" postgres -c "ALTER SYSTEM RESET synchronous_standby_names;" >/dev/null
psql_port "${LAB_PRIMARY_PORT}" postgres -c "SELECT pg_reload_conf();" >/dev/null
destroy_lab_standby "standby"
psql_port "${LAB_PRIMARY_PORT}" postgres -c "SELECT pg_drop_replication_slot(slot_name) FROM pg_replication_slots WHERE slot_name = 'lab_p15';" >/dev/null || true
passed
