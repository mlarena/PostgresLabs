#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_14_locks_memory"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" -c "CREATE EXTENSION pg_buffercache;" >/dev/null
psql_db "${DB}" -c "CREATE TABLE accounts(acc_no int, amount numeric); INSERT INTO accounts VALUES (1,1000),(2,2000),(3,3000);" >/dev/null
pins="$(psql_at "${DB}" "BEGIN; DECLARE c CURSOR FOR SELECT * FROM accounts; FETCH c; SELECT COALESCE(max(pinning_backends),0) FROM pg_buffercache WHERE relfilenode = pg_relation_filenode('accounts') AND relforknumber = 0; COMMIT;")"
if [ "${pins}" -lt 1 ]; then
    echo "ERROR: open cursor did not pin a buffer (pinning_backends=${pins})." >&2
    exit 1
fi
echo "OK: open cursor pins the heap buffer (pinning_backends=${pins})."

drop_lab_db "${DB}"
passed
