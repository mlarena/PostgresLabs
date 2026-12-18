#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_16_logical_overview"
trap 'on_lab_error $LINENO' ERR

ensure_lab_primary
PORT="${LAB_PRIMARY_PORT}"
psql_port "${PORT}" postgres -c "DROP DATABASE IF EXISTS ${DB};" >/dev/null || true
psql_port "${PORT}" postgres -c "DROP DATABASE IF EXISTS ${DB}_sub;" >/dev/null || true
psql_port "${PORT}" postgres -c "CREATE DATABASE ${DB};" >/dev/null
psql_port "${PORT}" postgres -c "CREATE DATABASE ${DB}_sub;" >/dev/null
psql_port "${PORT}" "${DB}" <<'SQL' >/dev/null
CREATE TABLE test(id int PRIMARY KEY);
INSERT INTO test VALUES (1);
CREATE PUBLICATION lab_pub FOR TABLE test;
SELECT pg_create_logical_replication_slot('lab_slot','pgoutput');
SQL
psql_port "${PORT}" "${DB}_sub" -c "CREATE TABLE test(id int PRIMARY KEY);" >/dev/null
psql_port "${PORT}" "${DB}_sub" -c "CREATE SUBSCRIPTION lab_sub CONNECTION 'host=${LAB_SOCK} port=${PORT} user=${PG_USER} dbname=${DB}' PUBLICATION lab_pub WITH (slot_name = lab_slot, create_slot = false, copy_data = true);" >/dev/null
sleep 2
n="$(psql_port_at "${PORT}" "${DB}_sub" "SELECT count(*) FROM test")"
assert_eq "${n}" "1" "logical copy of the seeded row"
psql_port "${PORT}" "${DB}" -c "INSERT INTO test VALUES (2);" >/dev/null
sleep 2
n="$(psql_port_at "${PORT}" "${DB}_sub" "SELECT count(*) FROM test")"
assert_eq "${n}" "2" "row replicated after insert"
psql_port "${PORT}" "${DB}_sub" -c "DROP SUBSCRIPTION lab_sub;" >/dev/null
psql_port "${PORT}" "${DB}" -c "SELECT pg_drop_replication_slot(slot_name) FROM pg_replication_slots WHERE slot_name = 'lab_slot';" >/dev/null || true
psql_port "${PORT}" "${DB}" -c "DROP PUBLICATION lab_pub;" >/dev/null
psql_port "${PORT}" postgres -c "DROP DATABASE ${DB}_sub;" >/dev/null
psql_port "${PORT}" postgres -c "DROP DATABASE ${DB};" >/dev/null
passed
