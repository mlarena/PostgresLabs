#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_03_snapshots"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" -c "CREATE TABLE t(n int); INSERT INTO t VALUES (1);" >/dev/null
dir="$(mktemp -d)"
psql_db "${DB}" -At >"${dir}/a.out" <<'SQL' &
BEGIN ISOLATION LEVEL REPEATABLE READ;
SELECT count(*) FROM t;
SELECT pg_sleep(2);
SELECT count(*) FROM t;
COMMIT;
SQL
apid=$!
sleep 0.4
psql_db "${DB}" -c "DELETE FROM t;" >/dev/null
wait "${apid}"
after="$(awk 'NF { last=$0 } END { print last }' "${dir}/a.out")"
rm -rf "${dir}"
assert_eq "${after}" "1" "repeatable read still sees the deleted row"
snap="$(psql_at "${DB}" "BEGIN ISOLATION LEVEL REPEATABLE READ; SELECT pg_current_snapshot(); COMMIT;")"
echo "OK: snapshot text looks like '${snap}'."
case "${snap}" in
    *:*) ;;
    *) echo "ERROR: snapshot '${snap}' has no xmin:xmax form." >&2; exit 1 ;;
esac

drop_lab_db "${DB}"
passed
