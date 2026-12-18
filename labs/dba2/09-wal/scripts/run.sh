#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_09_wal"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" -c "CREATE EXTENSION pg_walinspect;" >/dev/null
start="$(psql_at "${DB}" "SELECT pg_current_wal_insert_lsn()")"
psql_db "${DB}" <<'SQL' >/dev/null
CREATE TABLE t(id int PRIMARY KEY, s text);
INSERT INTO t VALUES (1,'A'), (2,'B'), (3,'C');
SQL
end="$(psql_at "${DB}" "SELECT pg_current_wal_insert_lsn()")"
bytes="$(psql_at "${DB}" "SELECT '${end}'::pg_lsn - '${start}'::pg_lsn")"
if [ "${bytes}" -lt 100 ]; then
    echo "ERROR: WAL growth ${bytes} is too small." >&2
    exit 1
fi
kinds="$(psql_at "${DB}" "SELECT count(DISTINCT resource_manager) FROM pg_get_wal_records_info('${start}', '${end}')")"
if [ "${kinds}" -lt 3 ]; then
    echo "ERROR: expected several resource managers, got ${kinds}." >&2
    exit 1
fi
echo "OK: insert generated ${bytes} bytes across ${kinds} resource managers."

drop_lab_db "${DB}"

# Crash recovery on the disposable lab primary.
ensure_lab_primary
LDATA="${LAB_ROOT}/primary"
LOG="${LDATA}/server.log"
psql_port "${LAB_PRIMARY_PORT}" postgres -c "DROP TABLE IF EXISTS lab_crash; CREATE TABLE lab_crash(id int PRIMARY KEY); INSERT INTO lab_crash VALUES (1);" >/dev/null
lines_before="$(wc -l < "${LOG}")"
sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -h "${LAB_SOCK}" -p "${LAB_PRIMARY_PORT}" -d postgres \
    -c "BEGIN; INSERT INTO lab_crash VALUES (2); SELECT pg_sleep(10); COMMIT;" >/tmp/lab-crash.out 2>&1 &
bpid=$!
sleep 1
ppid="$(head -n 1 "${LDATA}/postmaster.pid")"
sudo kill -QUIT "${ppid}"
set +e
wait "${bpid}"
set -e
start_lab_postmaster "${LDATA}"
rows="$(psql_port_at "${LAB_PRIMARY_PORT}" postgres "SELECT count(*) FROM lab_crash")"
assert_eq "${rows}" "1" "only the committed row survived the crash"
recovery_log="$(tail -n +$((lines_before + 1)) "${LOG}")"
grep -Eq "database system was interrupted|redo starts at" <<< "${recovery_log}" || {
    echo "ERROR: crash recovery was not logged." >&2
    printf '%s\n' "${recovery_log}" >&2
    exit 1
}
echo "OK: postmaster crash was recovered from WAL."
psql_port "${LAB_PRIMARY_PORT}" postgres -c "DROP TABLE lab_crash;" >/dev/null
passed
