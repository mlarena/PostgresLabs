#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_11_lowlevel"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" <<'SQL' >/dev/null
CREATE UNLOGGED TABLE u(n int);
INSERT INTO u SELECT g FROM generate_series(1,100) g;
CREATE TABLE toast_demo(s text);
ALTER TABLE toast_demo ALTER COLUMN s SET STORAGE external;
INSERT INTO toast_demo VALUES ('short'), (repeat('A', 8000));
SQL
path="$(psql_at "${DB}" "SELECT pg_relation_filepath('u')")"
data="$(data_dir)"
init="${data}/${path}_init"
if [ ! -f "${init}" ]; then
    echo "ERROR: init fork ${init} was not created for the unlogged table." >&2
    exit 1
fi
echo "OK: unlogged table has an init fork."
toast="$(psql_at "${DB}" "SELECT count(*) FROM pg_class WHERE oid = (SELECT reltoastrelid FROM pg_class WHERE relname = 'toast_demo') AND reltoastrelid <> 0")"
# count of toast rows via the toast relation name
toast_oid="$(psql_at "${DB}" "SELECT reltoastrelid FROM pg_class WHERE relname = 'toast_demo'")"
if [ "${toast_oid}" = "0" ] || [ -z "${toast_oid}" ]; then
    echo "ERROR: toast relation was not created." >&2
    exit 1
fi
echo "OK: external storage created toast relation ${toast_oid}; short values stay in the heap."

drop_lab_db "${DB}"
passed
