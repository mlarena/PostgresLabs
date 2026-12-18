#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_05_mvcc_overview"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" -c "CREATE TABLE t(n integer); INSERT INTO t VALUES (42);" >/dev/null

run_case() {
    local level="$1" expected="$2" dir
    dir="$(mktemp -d)"
    psql_db "${DB}" -At >"${dir}/a.out" 2>"${dir}/a.err" <<SQL &
BEGIN ISOLATION LEVEL ${level};
SELECT count(*) FROM t;
SELECT pg_sleep(2);
SELECT count(*) FROM t;
COMMIT;
SQL
    local apid=$!
    sleep 0.4
    psql_db "${DB}" -c "DELETE FROM t;" >/dev/null
    wait "${apid}"
    local after
    after="$(awk 'NF { last=$0 } END { print last }' "${dir}/a.out")"
    rm -rf "${dir}"
    assert_eq "${after}" "${expected}" "${level} second read"
    psql_db "${DB}" -c "TRUNCATE t; INSERT INTO t VALUES (42);" >/dev/null
}
run_case "READ COMMITTED" "0"
run_case "REPEATABLE READ" "1"

psql_db "${DB}" <<'SQL' >/dev/null
BEGIN;
CREATE TABLE ddl_probe(n int);
ROLLBACK;
SQL
gone="$(psql_at "${DB}" "SELECT to_regclass('public.ddl_probe') IS NULL")"
assert_eq "${gone}" "t" "CREATE TABLE rolled back"

drop_lab_db "${DB}"
passed
