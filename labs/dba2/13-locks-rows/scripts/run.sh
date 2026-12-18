#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_13_locks_rows"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" -c "CREATE TABLE accounts(acc_no int, amount numeric); INSERT INTO accounts VALUES (1,1000),(2,2000);" >/dev/null
dir="$(mktemp -d)"
psql_db "${DB}" >"${dir}/a.out" <<'SQL' &
BEGIN;
UPDATE accounts SET amount = amount + 1 WHERE acc_no = 1;
SELECT pg_sleep(3);
COMMIT;
SQL
sleep 0.5
set +e
psql_db "${DB}" -c "SET lock_timeout = '200ms'; UPDATE accounts SET amount = amount + 1 WHERE acc_no = 1;" >"${dir}/b.out" 2>&1
rc=$?
set -e
wait || true
if [ "${rc}" -eq 0 ]; then
    echo "ERROR: second UPDATE did not wait on the first transaction." >&2
    exit 1
fi
grep -q -E "lock timeout|canceling statement" "${dir}/b.out"
echo "OK: second UPDATE waited on the row lock and hit lock_timeout."
rm -rf "${dir}"

drop_lab_db "${DB}"
passed
