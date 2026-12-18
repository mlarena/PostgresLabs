#!/bin/bash
# Two real sessions: Read Committed sees a committed delete, Repeatable Read
# keeps the first snapshot, and ROLLBACK undoes CREATE TABLE.
# Console output is ASCII-only.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server

DB="lab_mvcc_overview"
PSQL=(sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -v ON_ERROR_STOP=1 -p "${PG_PORT}")

"${PSQL[@]}" -d postgres -c "DROP DATABASE IF EXISTS ${DB};" -c "CREATE DATABASE ${DB};"
"${PSQL[@]}" -d "${DB}" -c "CREATE TABLE t(n integer); INSERT INTO t VALUES (42);"

run_case() {
    local level="$1"
    local expected="$2"
    local dir
    dir="$(mktemp -d)"
    "${PSQL[@]}" -d "${DB}" >"${dir}/a.out" 2>"${dir}/a.err" <<SQL &
BEGIN ISOLATION LEVEL ${level};
SELECT count(*) AS before FROM t;
SELECT pg_sleep(2);
SELECT count(*) AS after FROM t;
COMMIT;
SQL
    local apid=$!
    sleep 0.5
    "${PSQL[@]}" -d "${DB}" -c "DELETE FROM t;"
    wait "${apid}"
    local after
    after="$(awk '/^ after$/{getline; gsub(/ /,""); print; exit}' "${dir}/a.out")"
    if [ "${after}" != "${expected}" ]; then
        echo "ERROR: ${level} saw '${after}' rows, expected ${expected}." >&2
        cat "${dir}/a.out" "${dir}/a.err" >&2
        rm -rf "${dir}"
        exit 1
    fi
    echo "OK: ${level} second read returned ${after}."
    rm -rf "${dir}"
    "${PSQL[@]}" -d "${DB}" -c "TRUNCATE t; INSERT INTO t VALUES (42);"
}

run_case "READ COMMITTED" "0"
run_case "REPEATABLE READ" "1"

"${PSQL[@]}" -d "${DB}" <<'SQL'
BEGIN;
CREATE TABLE ddl_probe(n int);
INSERT INTO ddl_probe VALUES (1);
ROLLBACK;
SQL
gone="$("${PSQL[@]}" -d "${DB}" -At -c "SELECT to_regclass('public.ddl_probe') IS NULL;")"
if [ "${gone}" != "t" ]; then
    echo "ERROR: CREATE TABLE survived ROLLBACK." >&2
    exit 1
fi
echo "OK: DDL was rolled back."

"${PSQL[@]}" -d postgres -c "DROP DATABASE IF EXISTS ${DB};"
echo "LAB CHECK PASSED"
