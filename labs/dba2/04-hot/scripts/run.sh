#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_04_hot"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" -c "CREATE EXTENSION pageinspect;" >/dev/null
psql_db "${DB}" <<'SQL' >/dev/null
CREATE TABLE t(id int PRIMARY KEY, s text) WITH (fillfactor = 70);
INSERT INTO t VALUES (1, 'A');
UPDATE t SET s = 'B';
UPDATE t SET s = 'C';
SQL
idx="$(psql_at "${DB}" "SELECT count(*) FROM bt_page_items('t_pkey', 1)")"
assert_eq "${idx}" "1" "HOT update did not add an index entry"
psql_db "${DB}" -c "UPDATE t SET id = 2;" >/dev/null
idx="$(psql_at "${DB}" "SELECT count(*) FROM bt_page_items('t_pkey', 1)")"
if [ "${idx}" -lt 2 ]; then
    echo "ERROR: updating the indexed column should add an index entry, got ${idx}." >&2
    exit 1
fi
echo "OK: non-HOT update added an index entry (count=${idx})."

drop_lab_db "${DB}"
passed
