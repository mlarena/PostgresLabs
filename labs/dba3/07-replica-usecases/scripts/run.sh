#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_07_replica_usecases"
trap 'on_lab_error $LINENO' ERR

ensure_lab_primary
destroy_lab_standby "standby"
destroy_lab_standby "cascade"
psql_port "${LAB_PRIMARY_PORT}" postgres -c "SELECT pg_drop_replication_slot(slot_name) FROM pg_replication_slots WHERE slot_name = 'lab_beta';" >/dev/null || true

sudo -u "${PG_USER}" -H "${PG_BIN}/pg_basebackup" -d "$(lab_conninfo "${LAB_PRIMARY_PORT}" lab_beta)" \
    --checkpoint=fast -R --create-slot --slot=lab_beta --pgdata="${LAB_ROOT}/standby"
sudo -u "${PG_USER}" tee -a "${LAB_ROOT}/standby/postgresql.auto.conf" >/dev/null <<EOF
port = ${LAB_STANDBY_PORT}
unix_socket_directories = '${LAB_SOCK}'
max_wal_senders = 10
max_replication_slots = 10
EOF
start_lab_postmaster "${LAB_ROOT}/standby"

sudo -u "${PG_USER}" -H "${PG_BIN}/pg_basebackup" -d "$(lab_conninfo "${LAB_STANDBY_PORT}" lab_gamma)" \
    --checkpoint=fast -R --create-slot --slot=lab_gamma --pgdata="${LAB_ROOT}/cascade"
sudo -u "${PG_USER}" tee -a "${LAB_ROOT}/cascade/postgresql.auto.conf" >/dev/null <<EOF
port = ${LAB_CASCADE_PORT}
unix_socket_directories = '${LAB_SOCK}'
recovery_min_apply_delay = '2s'
EOF
start_lab_postmaster "${LAB_ROOT}/cascade"

psql_port "${LAB_PRIMARY_PORT}" postgres -c "DROP TABLE IF EXISTS lab_cascade; CREATE TABLE lab_cascade(n int); INSERT INTO lab_cascade VALUES (1);" >/dev/null
sleep 1
mid="$(psql_port_at "${LAB_STANDBY_PORT}" postgres "SELECT max(n) FROM lab_cascade")"
assert_eq "${mid}" "1" "middle replica applied the row"
late="$(psql_port_at "${LAB_CASCADE_PORT}" postgres "SELECT count(*) FROM lab_cascade")"
assert_eq "${late}" "0" "cascade delay has not applied the row yet"
sleep 3
late="$(psql_port_at "${LAB_CASCADE_PORT}" postgres "SELECT max(n) FROM lab_cascade")"
assert_eq "${late}" "1" "cascade applied the row after the delay"

sudo -u "${PG_USER}" -H "${PG_BIN}/pg_ctl" -D "${LAB_ROOT}/primary" -m fast stop
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_ctl" -D "${LAB_ROOT}/standby" promote
sleep 1
psql_port "${LAB_STANDBY_PORT}" postgres -c "INSERT INTO lab_cascade VALUES (2);" >/dev/null
sleep 4
got="$(psql_port_at "${LAB_CASCADE_PORT}" postgres "SELECT max(n) FROM lab_cascade")"
assert_eq "${got}" "2" "cascade followed the promoted middle server"

destroy_lab_standby "cascade"
destroy_lab_standby "standby"
destroy_lab_standby "primary"
passed
