#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_02_base_backup"
trap 'on_lab_error $LINENO' ERR

ensure_lab_primary
PORT="${LAB_PRIMARY_PORT}"
tsdir="${LAB_ROOT}/ts_base_backup"
tsrestore="${LAB_ROOT}/ts_restore"
backup="${LAB_ROOT}/backup-ts"
restored="${LAB_ROOT}/restored-ts"

destroy_lab_standby "restored-ts"
sudo -u "${PG_USER}" rm -rf "${tsdir}" "${tsrestore}" "${backup}"
sudo -u "${PG_USER}" mkdir -p "${tsdir}" "${tsrestore}"
sudo -u "${PG_USER}" chmod 700 "${tsdir}" "${tsrestore}"
psql_port "${PORT}" postgres -c "DROP DATABASE IF EXISTS ${DB};" >/dev/null || true
psql_port "${PORT}" postgres -c "CREATE DATABASE ${DB};" >/dev/null
psql_port "${PORT}" postgres -c "DROP TABLESPACE IF EXISTS lab_base_ts;" >/dev/null || true
psql_port "${PORT}" postgres -c "CREATE TABLESPACE lab_base_ts OWNER ${PG_USER} LOCATION '${tsdir}';" >/dev/null
psql_port "${PORT}" "${DB}" -c "CREATE TABLE t(s text) TABLESPACE lab_base_ts; INSERT INTO t VALUES ('hello');" >/dev/null
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_basebackup" -h "${LAB_SOCK}" -p "${PORT}" --checkpoint=fast \
    --format=tar --compress=client-gzip --pgdata="${backup}"
test -f "${backup}/base.tar.gz"
n="$(find "${backup}" -name '*.tar.gz' | wc -l)"
if [ "${n}" -lt 2 ]; then
    echo "ERROR: expected a tablespace archive in addition to base.tar.gz, found ${n}." >&2
    find "${backup}" -type f >&2
    exit 1
fi
echo "OK: tar backup has ${n} archives, including the tablespace."

oid="$(psql_port_at "${PORT}" postgres "SELECT oid FROM pg_tablespace WHERE spcname = 'lab_base_ts'")"
sudo -u "${PG_USER}" mkdir -p "${restored}/pg_wal"
sudo -u "${PG_USER}" tar -xzf "${backup}/base.tar.gz" -C "${restored}"
sudo -u "${PG_USER}" tar -xzf "${backup}/pg_wal.tar.gz" -C "${restored}/pg_wal"
sudo -u "${PG_USER}" tar -xzf "${backup}/${oid}.tar.gz" -C "${tsrestore}"
test -f "${restored}/tablespace_map"
sudo -u "${PG_USER}" awk -v p="${tsrestore}" '{ $2 = p; print }' "${restored}/tablespace_map" > "${restored}/tablespace_map.new"
sudo -u "${PG_USER}" mv "${restored}/tablespace_map.new" "${restored}/tablespace_map"
sudo -u "${PG_USER}" tee -a "${restored}/postgresql.auto.conf" >/dev/null <<EOF
port = ${LAB_STANDBY_PORT}
unix_socket_directories = '${LAB_SOCK}'
EOF
start_lab_postmaster "${restored}"
got="$(psql_port_at "${LAB_STANDBY_PORT}" "${DB}" "SELECT s FROM t")"
assert_eq "${got}" "hello" "restored tablespace table is readable"
echo "OK: tar backup restored on port ${LAB_STANDBY_PORT} with tablespace_map updated."

destroy_lab_standby "restored-ts"
psql_port "${PORT}" "${DB}" -c "DROP TABLE t;" >/dev/null
psql_port "${PORT}" postgres -c "DROP DATABASE ${DB};" >/dev/null
psql_port "${PORT}" postgres -c "DROP TABLESPACE lab_base_ts;" >/dev/null
sudo -u "${PG_USER}" rm -rf "${tsdir}" "${tsrestore}" "${backup}"
passed
