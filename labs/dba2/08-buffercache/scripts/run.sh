#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_08_buffercache"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" -c "CREATE EXTENSION pg_buffercache;" >/dev/null
psql_db "${DB}" <<'SQL' >/dev/null
CREATE TABLE t(n int);
INSERT INTO t SELECT 1 FROM generate_series(1,10000);
VACUUM t;
SQL
pages="$(psql_at "${DB}" "SELECT pg_relation_size('t') / current_setting('block_size')::int")"
bufs="$(psql_at "${DB}" "SELECT count(*) FROM pg_buffercache b JOIN pg_class c ON b.relfilenode = c.relfilenode WHERE c.relname = 't' AND b.relforknumber = 0")"
echo "OK: table uses ${pages} heap pages on disk and ${bufs} heap buffers in cache."
if [ "${bufs}" -lt 1 ]; then
    echo "ERROR: table is not in the buffer cache after INSERT." >&2
    exit 1
fi
psql_db "${DB}" -c "CHECKPOINT;" >/dev/null
dirty="$(psql_at "${DB}" "SELECT count(*) FROM pg_buffercache b JOIN pg_class c ON b.relfilenode = c.relfilenode WHERE c.relname = 't' AND b.isdirty")"
assert_eq "${dirty}" "0" "dirty buffers after CHECKPOINT"

drop_lab_db "${DB}"
passed
