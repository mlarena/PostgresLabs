#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_05_switchover"
trap 'on_lab_error $LINENO' ERR

ensure_lab_primary
destroy_lab_standby "standby"
psql_port "${LAB_PRIMARY_PORT}" postgres -c "SELECT pg_drop_replication_slot(slot_name) FROM pg_replication_slots WHERE slot_name = 'lab_switch';" >/dev/null || true
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_basebackup" -d "$(lab_conninfo "${LAB_PRIMARY_PORT}" lab_switch)" \
    --checkpoint=fast -R --create-slot --slot=lab_switch --pgdata="${LAB_ROOT}/standby"
sudo -u "${PG_USER}" tee -a "${LAB_ROOT}/standby/postgresql.auto.conf" >/dev/null <<EOF
port = ${LAB_STANDBY_PORT}
unix_socket_directories = '${LAB_SOCK}'
EOF
start_lab_postmaster "${LAB_ROOT}/standby"
psql_port "${LAB_PRIMARY_PORT}" postgres -c "DROP TABLE IF EXISTS lab_switch; CREATE TABLE lab_switch(n int); INSERT INTO lab_switch VALUES (1);" >/dev/null
sleep 1

# Simulate a crash of the primary, then promote the standby.
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_ctl" -D "${LAB_ROOT}/primary" -m immediate stop || true
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_ctl" -D "${LAB_ROOT}/standby" promote
sleep 1
recovery="$(psql_port_at "${LAB_STANDBY_PORT}" postgres "SELECT pg_is_in_recovery()")"
assert_eq "${recovery}" "f" "standby promoted to primary"
psql_port "${LAB_STANDBY_PORT}" postgres -c "INSERT INTO lab_switch VALUES (2);" >/dev/null
echo "OK: promoted standby accepts writes."

# Rebuild the old primary as a standby of the new primary.
destroy_lab_standby "primary"
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_basebackup" -d "$(lab_conninfo "${LAB_STANDBY_PORT}" lab_rebuilt)" \
    --checkpoint=fast -R --pgdata="${LAB_ROOT}/primary"
sudo -u "${PG_USER}" tee -a "${LAB_ROOT}/primary/postgresql.auto.conf" >/dev/null <<EOF
port = ${LAB_PRIMARY_PORT}
unix_socket_directories = '${LAB_SOCK}'
EOF
start_lab_postmaster "${LAB_ROOT}/primary"
got="$(psql_port_at "${LAB_PRIMARY_PORT}" postgres "SELECT max(n) FROM lab_switch")"
assert_eq "${got}" "2" "rebuilt old primary saw the new row"
recovery="$(psql_port_at "${LAB_PRIMARY_PORT}" postgres "SELECT pg_is_in_recovery()")"
assert_eq "${recovery}" "t" "rebuilt node is a standby"

destroy_lab_standby "standby"
destroy_lab_standby "primary"
echo "OK: both lab servers stopped and removed. Another lab will recreate the primary."
passed
