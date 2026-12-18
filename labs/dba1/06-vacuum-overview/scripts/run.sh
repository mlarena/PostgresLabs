#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_06_vacuum_overview"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db postgres -c "ALTER DATABASE ${DB} SET autovacuum = off;" >/dev/null
psql_db "${DB}" <<'SQL' >/dev/null
CREATE TABLE t(n numeric);
CREATE INDEX t_n ON t(n);
INSERT INTO t SELECT random() FROM generate_series(1,100000);
SQL
read_size() { psql_at "${DB}" "SELECT pg_table_size('t'), pg_indexes_size('t')"; }
before="$(read_size)"
psql_db "${DB}" -c "UPDATE t SET n = n WHERE n < 0.5;" >/dev/null
psql_db "${DB}" -c "UPDATE t SET n = n WHERE n < 0.5;" >/dev/null
bloated="$(read_size)"
psql_db "${DB}" -c "VACUUM FULL t;" >/dev/null
shrunk="$(read_size)"
python3 - "$before" "$bloated" "$shrunk" <<'PY'
import sys
def pair(s):
    a, b = s.split("|")
    return int(a), int(b)
b_t, b_i = pair(sys.argv[1])
u_t, u_i = pair(sys.argv[2])
f_t, _ = pair(sys.argv[3])
if not (u_t > b_t and u_i > b_i and f_t < u_t):
    raise SystemExit(f"sizes unexpected: before={sys.argv[1]} bloat={sys.argv[2]} full={sys.argv[3]}")
print("OK: updates bloated heap and index; VACUUM FULL shrank the heap.")
PY
psql_db postgres -c "ALTER DATABASE ${DB} RESET autovacuum;" >/dev/null

drop_lab_db "${DB}"
passed
