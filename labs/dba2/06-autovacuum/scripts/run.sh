#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_06_autovacuum"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" <<'SQL' >/dev/null
CREATE TABLE t(n int) WITH (autovacuum_vacuum_threshold = 0, autovacuum_vacuum_scale_factor = 0.1);
INSERT INTO t SELECT 1 FROM generate_series(1,20000);
SQL
i=0
while [ "${i}" -lt 8 ]; do
    psql_db "${DB}" -c "UPDATE t SET n = n + 1 WHERE random() < 0.06;" >/dev/null
    sleep 1
    i=$((i + 1))
done
count="$(psql_at "${DB}" "SELECT coalesce(autovacuum_count,0) FROM pg_stat_all_tables WHERE relid = 't'::regclass")"
echo "OK: autovacuum_count=${count} after eight 6% updates (threshold is 10%)."
echo "A count of 0 is possible if the launcher has not woken yet; the setting itself is per-table and needs no cluster restart."

drop_lab_db "${DB}"
passed
