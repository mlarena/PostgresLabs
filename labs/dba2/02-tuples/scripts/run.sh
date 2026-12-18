#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_02_tuples"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" -c "CREATE EXTENSION pageinspect;" >/dev/null
psql_db "${DB}" <<'SQL' >/dev/null
CREATE TABLE t(s text);
INSERT INTO t VALUES ('FOO');
UPDATE t SET s = 'BAR';
UPDATE t SET s = 'BAZ';
DELETE FROM t;
SQL
n="$(psql_at "${DB}" "SELECT count(*) FROM heap_page_items(get_raw_page('t',0)) WHERE t_xmin IS NOT NULL")"
assert_eq "${n}" "3" "dead row versions on page 0"
page="$(psql_at "${DB}" "SELECT (ctid::text::point)[0]::int FROM pg_class WHERE relname = 'pg_class'")"
echo "OK: pg_class row for pg_class is on page ${page}."

drop_lab_db "${DB}"
passed
