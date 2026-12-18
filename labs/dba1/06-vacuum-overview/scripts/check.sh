#!/bin/bash
# Vacuum size comparison on a disposable database.
# Turns autovacuum off for this database only (ALTER DATABASE), not the cluster.
# Console output is ASCII-only.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server

DB="lab_vacuum_overview"
PSQL=(sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -v ON_ERROR_STOP=1 -p "${PG_PORT}")
"${PSQL[@]}" -d postgres <<SQL
DROP DATABASE IF EXISTS ${DB};
CREATE DATABASE ${DB};
ALTER DATABASE ${DB} SET autovacuum = off;
SQL

size() {
    "${PSQL[@]}" -d "${DB}" -At -c "SELECT pg_table_size('t'), pg_indexes_size('t');"
}

"${PSQL[@]}" -d "${DB}" <<'SQL'
CREATE TABLE t(n numeric);
CREATE INDEX t_n ON t(n);
INSERT INTO t SELECT random() FROM generate_series(1,100000);
SQL

before="$(size)"
"${PSQL[@]}" -d "${DB}" -c "UPDATE t SET n = n WHERE n < 0.5;"
"${PSQL[@]}" -d "${DB}" -c "UPDATE t SET n = n WHERE n < 0.5;"
after_bloat="$(size)"
"${PSQL[@]}" -d "${DB}" -c "VACUUM FULL t;"
after_full="$(size)"

echo "before=${before}"
echo "after_updates=${after_bloat}"
echo "after_vacuum_full=${after_full}"

python - "$before" "$after_bloat" "$after_full" <<'PY'
import sys
def parse(s):
    a, b = s.split("|")
    return int(a), int(b)
b_table, b_idx = parse(sys.argv[1])
u_table, u_idx = parse(sys.argv[2])
f_table, f_idx = parse(sys.argv[3])
if u_table <= b_table:
    raise SystemExit("table did not grow after updates")
if u_idx <= b_idx:
    raise SystemExit("index did not grow after updates")
if f_table >= u_table:
    raise SystemExit("VACUUM FULL did not shrink the table")
print("OK: updates bloated heap and index; VACUUM FULL shrank the heap.")
PY

"${PSQL[@]}" -d postgres -c "DROP DATABASE IF EXISTS ${DB};"
echo "LAB CHECK PASSED"
