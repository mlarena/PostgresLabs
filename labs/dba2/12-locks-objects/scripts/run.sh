#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_12_locks_objects"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" <<'SQL' >/dev/null
CREATE TABLE accounts(acc_no int PRIMARY KEY, amount numeric);
INSERT INTO accounts VALUES (1,1000),(2,2000),(3,3000);
SQL
modes="$(psql_at "${DB}" "BEGIN; PERFORM * FROM accounts WHERE acc_no = 1; SELECT string_agg(DISTINCT mode, ',') FROM pg_locks WHERE pid = pg_backend_pid() AND locktype = 'relation'; COMMIT;")"
case "${modes}" in
    *AccessShareLock*) echo "OK: reader holds AccessShareLock (${modes})." ;;
    *) echo "ERROR: expected AccessShareLock, got '${modes}'." >&2; exit 1 ;;
esac
tuple="$(psql_at "${DB}" "BEGIN; PERFORM * FROM accounts WHERE acc_no = 1; SELECT count(*) FROM pg_locks WHERE pid = pg_backend_pid() AND locktype = 'tuple'; COMMIT;")"
assert_eq "${tuple}" "0" "plain read takes no tuple lock"

drop_lab_db "${DB}"
passed
