#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_07_freeze"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" -c "CREATE EXTENSION pageinspect;" >/dev/null
psql_db "${DB}" <<'SQL' >/dev/null
BEGIN;
CREATE TABLE t(n int);
COPY t FROM STDIN WITH (FREEZE);
1
2
3
\.
COMMIT;
SQL
frozen="$(psql_at "${DB}" "SELECT count(*) FROM heap_page_items(get_raw_page('t',0)) WHERE (t_infomask & 512) > 0 OR (t_infomask & 256) > 0")"
if [ "${frozen}" -lt 3 ]; then
    echo "ERROR: COPY FREEZE did not hint-bit the loaded rows (got ${frozen})." >&2
    exit 1
fi
echo "OK: COPY FREEZE set hint bits on ${frozen} rows."

drop_lab_db "${DB}"
passed
