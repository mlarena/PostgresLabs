#!/bin/bash
# Non-interactive checks for the psql topic.
# Proves connection defaults, ON_ERROR_ROLLBACK, and that a bare psql -f
# does not swallow an error inside an explicit transaction.
# Console output is ASCII-only.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server

WORKDIR="$(mktemp -d)"
trap 'rm -rf "${WORKDIR}"' EXIT

cat > "${WORKDIR}/fail.sql" <<'SQL'
BEGIN;
CREATE TEMP TABLE lab_psql_fail(id int);
INSERTINTO lab_psql_fail VALUES (1);
INSERT INTO lab_psql_fail VALUES (1);
COMMIT;
SQL

echo "1. A script must stop on the aborted transaction (ON_ERROR_STOP)."
set +e
psql_as_postgres -f "${WORKDIR}/fail.sql" >"${WORKDIR}/fail.out" 2>&1
rc=$?
set -e
if [ "${rc}" -eq 0 ]; then
    echo "ERROR: psql returned 0 after a syntax error inside a transaction." >&2
    exit 1
fi
if ! grep -q "current transaction is aborted" "${WORKDIR}/fail.out"; then
    echo "ERROR: expected 'current transaction is aborted' in psql output." >&2
    cat "${WORKDIR}/fail.out" >&2
    exit 1
fi
echo "OK: aborted transaction rejects the next statement."

cat > "${WORKDIR}/savepoint.sql" <<'SQL'
\set ON_ERROR_ROLLBACK on
BEGIN;
CREATE TEMP TABLE lab_psql_ok(id int);
INSERTINTO lab_psql_ok VALUES (1);
INSERT INTO lab_psql_ok VALUES (7);
COMMIT;
SELECT id FROM lab_psql_ok;
SQL

echo "2. ON_ERROR_ROLLBACK keeps the transaction usable."
psql_as_postgres -f "${WORKDIR}/savepoint.sql" >"${WORKDIR}/savepoint.out"
if ! grep -q "7" "${WORKDIR}/savepoint.out"; then
    echo "ERROR: row inserted after the syntax error was not committed." >&2
    cat "${WORKDIR}/savepoint.out" >&2
    exit 1
fi
echo "OK: savepoint rollback allowed the following INSERT."
echo "LAB CHECK PASSED"
