#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_02_psql"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
dir="$(mktemp -d)"
trap 'rm -rf "${dir}"' EXIT

# Aborted explicit transaction rejects the next statement.
cat > "${dir}/fail.sql" <<'SQL'
BEGIN;
CREATE TEMP TABLE lab_psql(id int);
INSERTINTO lab_psql VALUES (1);
INSERT INTO lab_psql VALUES (1);
COMMIT;
SQL
set +e
psql_db "${DB}" -f "${dir}/fail.sql" >"${dir}/fail.out" 2>&1
rc=$?
set -e
if [ "${rc}" -eq 0 ]; then
    echo "ERROR: psql returned 0 after a syntax error inside a transaction." >&2
    exit 1
fi
grep -q "current transaction is aborted" "${dir}/fail.out"
echo "OK: aborted transaction rejects the next statement."

# ON_ERROR_ROLLBACK issues a savepoint, so the next statement can proceed.
cat > "${dir}/ok.sql" <<'SQL'
\set ON_ERROR_ROLLBACK on
BEGIN;
CREATE TEMP TABLE lab_psql_ok(id int);
INSERTINTO lab_psql_ok VALUES (1);
INSERT INTO lab_psql_ok VALUES (7);
COMMIT;
SELECT id FROM lab_psql_ok;
SQL
psql_db "${DB}" -f "${dir}/ok.sql" >"${dir}/ok.out"
grep -q "^7$" "${dir}/ok.out" || grep -q " 7" "${dir}/ok.out"
echo "OK: ON_ERROR_ROLLBACK kept the transaction usable."

# interactive does not install savepoints for -f scripts.
cat > "${dir}/interactive.sql" <<'SQL'
\set ON_ERROR_ROLLBACK interactive
BEGIN;
CREATE TEMP TABLE lab_psql_i(id int);
INSERTINTO lab_psql_i VALUES (1);
INSERT INTO lab_psql_i VALUES (1);
COMMIT;
SQL
set +e
psql_db "${DB}" -f "${dir}/interactive.sql" >"${dir}/interactive.out" 2>&1
rc=$?
set -e
if [ "${rc}" -eq 0 ]; then
    echo "ERROR: ON_ERROR_ROLLBACK interactive swallowed a script error." >&2
    exit 1
fi
echo "OK: ON_ERROR_ROLLBACK interactive does not apply to scripts."

drop_lab_db "${DB}"
passed
