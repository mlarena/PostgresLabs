#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_10_tablespaces"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
tsdir="/var/lib/postgresql/ts_lab_${DB}"
sudo -u "${PG_USER}" mkdir -p "${tsdir}"
sudo -u "${PG_USER}" chmod 700 "${tsdir}"
psql_db "${DB}" -c "DROP TABLESPACE IF EXISTS lab_ts;" >/dev/null || true
psql_db "${DB}" -c "CREATE TABLESPACE lab_ts LOCATION '${tsdir}';" >/dev/null
psql_db "${DB}" -c "CREATE TABLE t(n int) TABLESPACE lab_ts; INSERT INTO t VALUES (1);" >/dev/null
spc="$(psql_at "${DB}" "SELECT spcname FROM pg_tablespace WHERE oid = (SELECT reltablespace FROM pg_class WHERE relname = 't')")"
assert_eq "${spc}" "lab_ts" "table tablespace"
oid="$(psql_at "${DB}" "SELECT oid FROM pg_tablespace WHERE spcname = 'lab_ts'")"
data="$(data_dir)"
link="${data}/pg_tblspc/${oid}"
if [ ! -L "${link}" ]; then
    echo "ERROR: ${link} is not a symlink." >&2
    exit 1
fi
echo "OK: pg_tblspc/${oid} -> $(readlink "${link}")"
psql_db "${DB}" -c "DROP TABLE t; DROP TABLESPACE lab_ts;" >/dev/null
sudo -u "${PG_USER}" rm -rf "${tsdir}"
echo "OK: tablespace removed."

drop_lab_db "${DB}"

# template1 tablespace change is exercised on the disposable lab primary.
ensure_lab_primary
PORT="${LAB_PRIMARY_PORT}"
tsdir2="${LAB_ROOT}/ts_template1"
sudo -u "${PG_USER}" mkdir -p "${tsdir2}"
sudo -u "${PG_USER}" chmod 700 "${tsdir2}"
psql_port "${PORT}" postgres -c "DROP DATABASE IF EXISTS lab_tpl_check;" >/dev/null || true
psql_port "${PORT}" postgres -c "DROP TABLESPACE IF EXISTS lab_ts_tpl;" >/dev/null || true
psql_port "${PORT}" postgres -c "CREATE TABLESPACE lab_ts_tpl LOCATION '${tsdir2}';" >/dev/null
psql_port "${PORT}" postgres -c "ALTER DATABASE template1 SET TABLESPACE lab_ts_tpl;" >/dev/null
psql_port "${PORT}" postgres -c "CREATE DATABASE lab_tpl_check;" >/dev/null
spc="$(psql_port_at "${PORT}" postgres "SELECT t.spcname FROM pg_database d JOIN pg_tablespace t ON t.oid = d.dattablespace WHERE d.datname = 'lab_tpl_check'")"
assert_eq "${spc}" "lab_ts_tpl" "new database inherited template1 tablespace"
psql_port "${PORT}" postgres -c "ALTER DATABASE template1 SET TABLESPACE pg_default;" >/dev/null
psql_port "${PORT}" postgres -c "DROP DATABASE lab_tpl_check;" >/dev/null
psql_port "${PORT}" postgres -c "DROP TABLESPACE lab_ts_tpl;" >/dev/null
sudo -u "${PG_USER}" rm -rf "${tsdir2}"
echo "OK: template1 tablespace was changed and reverted."
passed
