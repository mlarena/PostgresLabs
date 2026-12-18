#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_04_physical_replica"
trap 'on_lab_error $LINENO' ERR

ensure_lab_primary
destroy_lab_standby "standby"
psql_port "${LAB_PRIMARY_PORT}" postgres -c "SELECT pg_drop_replication_slot(slot_name) FROM pg_replication_slots WHERE slot_name = 'lab_standby';" >/dev/null || true
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_basebackup" -d "$(lab_conninfo "${LAB_PRIMARY_PORT}" lab_standby)" \
    --checkpoint=fast -R --create-slot --slot=lab_standby --pgdata="${LAB_ROOT}/standby"
sudo -u "${PG_USER}" tee -a "${LAB_ROOT}/standby/postgresql.auto.conf" >/dev/null <<EOF
port = ${LAB_STANDBY_PORT}
unix_socket_directories = '${LAB_SOCK}'
EOF
start_lab_postmaster "${LAB_ROOT}/standby"

psql_port "${LAB_PRIMARY_PORT}" postgres -c "DROP TABLE IF EXISTS lab_phys; CREATE TABLE lab_phys(n int); INSERT INTO lab_phys VALUES (7);" >/dev/null
sleep 1
got="$(psql_port_at "${LAB_STANDBY_PORT}" postgres "SELECT max(n) FROM lab_phys")"
assert_eq "${got}" "7" "row reached the standby"
state="$(psql_port_at "${LAB_PRIMARY_PORT}" postgres "SELECT state FROM pg_stat_replication WHERE application_name = 'lab_standby'")"
assert_eq "${state}" "streaming" "standby is streaming"

psql_port "${LAB_PRIMARY_PORT}" postgres -c "ALTER SYSTEM SET synchronous_standby_names = 'lab_standby';" >/dev/null
psql_port "${LAB_PRIMARY_PORT}" postgres -c "SELECT pg_reload_conf();" >/dev/null
stop_lab_postmaster "${LAB_ROOT}/standby"
set +e
timeout 5s sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -v ON_ERROR_STOP=1 \
    -h "${LAB_SOCK}" -p "${LAB_PRIMARY_PORT}" -d postgres \
    -c "INSERT INTO lab_phys VALUES (8);" >/tmp/lab-sync.out 2>&1
rc=$?
set -e
if [ "${rc}" -eq 0 ]; then
    echo "ERROR: COMMIT finished while the synchronous standby was down." >&2
    exit 1
fi
echo "OK: commit blocked while the synchronous standby was down (rc=${rc})."
psql_port "${LAB_PRIMARY_PORT}" postgres -c "ALTER SYSTEM RESET synchronous_standby_names;" >/dev/null
psql_port "${LAB_PRIMARY_PORT}" postgres -c "SELECT pg_reload_conf();" >/dev/null
destroy_lab_standby "standby"
psql_port "${LAB_PRIMARY_PORT}" postgres -c "SELECT pg_drop_replication_slot(slot_name) FROM pg_replication_slots WHERE slot_name = 'lab_standby';" >/dev/null || true
passed
