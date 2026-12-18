#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_12_monitoring"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" <<'SQL' >/dev/null
CREATE TABLE t(n int);
INSERT INTO t SELECT 1 FROM generate_series(1,1000);
DELETE FROM t;
SQL
dead="$(psql_at "${DB}" "SELECT n_dead_tup FROM pg_stat_all_tables WHERE relid = 't'::regclass")"
if [ "${dead}" -lt 1000 ]; then
    echo "ERROR: n_dead_tup=${dead}, expected at least 1000 before VACUUM." >&2
    exit 1
fi
psql_db "${DB}" -c "VACUUM t;" >/dev/null
dead2="$(psql_at "${DB}" "SELECT n_dead_tup FROM pg_stat_all_tables WHERE relid = 't'::regclass")"
if [ "${dead2}" -ge "${dead}" ]; then
    echo "ERROR: VACUUM did not reduce n_dead_tup (${dead} -> ${dead2})." >&2
    exit 1
fi
echo "OK: n_dead_tup ${dead} -> ${dead2} after VACUUM."

drop_lab_db "${DB}"

ensure_lab_primary
PORT="${LAB_PRIMARY_PORT}"
psql_port "${PORT}" postgres -c "DROP TABLE IF EXISTS lab_deadlock; CREATE TABLE lab_deadlock(id int PRIMARY KEY, n int); INSERT INTO lab_deadlock VALUES (1,0),(2,0);" >/dev/null
cat > /tmp/lab-dl-a.sql <<'SQL'
BEGIN;
UPDATE lab_deadlock SET n = 1 WHERE id = 1;
SELECT pg_sleep(1);
UPDATE lab_deadlock SET n = 1 WHERE id = 2;
COMMIT;
SQL
cat > /tmp/lab-dl-b.sql <<'SQL'
BEGIN;
UPDATE lab_deadlock SET n = 2 WHERE id = 2;
SELECT pg_sleep(1);
UPDATE lab_deadlock SET n = 2 WHERE id = 1;
COMMIT;
SQL
sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -h "${LAB_SOCK}" -p "${PORT}" -d postgres -f /tmp/lab-dl-a.sql >/tmp/lab-dl-a.out 2>&1 &
apid=$!
sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -h "${LAB_SOCK}" -p "${PORT}" -d postgres -f /tmp/lab-dl-b.sql >/tmp/lab-dl-b.out 2>&1 &
bpid=$!
set +e
wait "${apid}"
wait "${bpid}"
set -e
if grep -q "deadlock detected" /tmp/lab-dl-a.out /tmp/lab-dl-b.out; then
    echo "OK: one session was aborted by a deadlock."
else
    echo "ERROR: deadlock was not detected." >&2
    cat /tmp/lab-dl-a.out /tmp/lab-dl-b.out >&2
    exit 1
fi
psql_port "${PORT}" postgres -c "DROP TABLE lab_deadlock;" >/dev/null
rm -f /tmp/lab-dl-a.sql /tmp/lab-dl-b.sql /tmp/lab-dl-a.out /tmp/lab-dl-b.out

avail="$(psql_port_at "${PORT}" postgres "SELECT count(*) FROM pg_available_extensions WHERE name = 'pg_stat_statements'")"
if [ "${avail}" -eq 0 ]; then
    echo "SKIP: pg_stat_statements is not installed in this PostgreSQL build."
else
    psql_port "${PORT}" postgres -c "DROP DATABASE IF EXISTS lab_stat;" >/dev/null || true
    psql_port "${PORT}" postgres -c "CREATE DATABASE lab_stat;" >/dev/null
    psql_port "${PORT}" postgres -c "ALTER SYSTEM SET shared_preload_libraries = 'pg_stat_statements';" >/dev/null
    stop_lab_postmaster "${LAB_ROOT}/primary"
    start_lab_postmaster "${LAB_ROOT}/primary"
    psql_port "${PORT}" lab_stat -c "CREATE EXTENSION pg_stat_statements;" >/dev/null
    psql_port "${PORT}" lab_stat -c "SELECT pg_stat_statements_reset();" >/dev/null
    psql_port "${PORT}" lab_stat -c "SELECT 1; SELECT 1;" >/dev/null
    calls="$(psql_port_at "${PORT}" lab_stat "SELECT coalesce(max(calls),0) FROM pg_stat_statements WHERE query LIKE 'SELECT%'")"
    if [ "${calls}" -lt 2 ]; then
        echo "ERROR: pg_stat_statements did not aggregate identical queries (calls=${calls})." >&2
        exit 1
    fi
    echo "OK: pg_stat_statements aggregated calls=${calls}."
    psql_port "${PORT}" postgres -c "DROP DATABASE lab_stat;" >/dev/null
    psql_port "${PORT}" postgres -c "ALTER SYSTEM RESET shared_preload_libraries;" >/dev/null
    stop_lab_postmaster "${LAB_ROOT}/primary"
    start_lab_postmaster "${LAB_ROOT}/primary"
fi
passed
