#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_01_isolation"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" -c "CREATE TABLE t(id int);" >/dev/null
dir="$(mktemp -d)"
psql_db "${DB}" -At >"${dir}/a.out" 2>"${dir}/a.err" <<'SQL' &
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT count(*) FROM t;
SELECT pg_sleep(2);
SELECT count(*) FROM t;
COMMIT;
SQL
apid=$!
sleep 0.4
psql_db "${DB}" -c "INSERT INTO t VALUES (1);" >/dev/null
wait "${apid}"
after="$(awk 'NF { last=$0 } END { print last }' "${dir}/a.out")"
rm -rf "${dir}"
assert_eq "${after}" "1" "read committed phantom"
psql_db "${DB}" <<'SQL' >/dev/null
BEGIN;
DROP TABLE t;
ROLLBACK;
SQL
exists="$(psql_at "${DB}" "SELECT to_regclass('public.t') IS NOT NULL")"
assert_eq "${exists}" "t" "DROP TABLE rolled back"

drop_lab_db "${DB}"
passed
