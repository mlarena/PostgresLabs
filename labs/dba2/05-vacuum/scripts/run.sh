#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_05_vacuum"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" <<'SQL' >/dev/null
CREATE TABLE t(id int) WITH (autovacuum_enabled = off);
INSERT INTO t SELECT g FROM generate_series(1,200000) g;
CREATE INDEX t_id ON t(id);
UPDATE t SET id = id + 1;
SQL
psql_db "${DB}" -c "SET maintenance_work_mem = '64kB'; VACUUM (VERBOSE) t;" > /tmp/lab-vacuum-verbose.txt
scans="$(grep -o 'index scans: [0-9]*' /tmp/lab-vacuum-verbose.txt | awk '{print $3}' | head -n 1)"
if [ -z "${scans}" ] || [ "${scans}" -lt 2 ]; then
    echo "ERROR: expected multiple index scans, got '${scans}'." >&2
    cat /tmp/lab-vacuum-verbose.txt >&2
    exit 1
fi
echo "OK: VACUUM scanned the index ${scans} times with a tiny maintenance_work_mem."
rm -f /tmp/lab-vacuum-verbose.txt
before="$(psql_at "${DB}" "SELECT pg_table_size('t')")"
psql_db "${DB}" -c "DELETE FROM t WHERE id % 10 <> 0; VACUUM t;" >/dev/null
after="$(psql_at "${DB}" "SELECT pg_table_size('t')")"
psql_db "${DB}" -c "VACUUM FULL t;" >/dev/null
full="$(psql_at "${DB}" "SELECT pg_table_size('t')")"
if [ "${full}" -ge "${after}" ]; then
    echo "ERROR: VACUUM FULL did not shrink the table (${after} -> ${full})." >&2
    exit 1
fi
echo "OK: plain VACUUM kept the file (${before} -> ${after}); VACUUM FULL shrank it to ${full}."

drop_lab_db "${DB}"
passed
