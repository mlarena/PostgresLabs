#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_01_logical_backup"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" <<'SQL' >/dev/null
CREATE TABLE t(id int GENERATED ALWAYS AS IDENTITY PRIMARY KEY, s text);
INSERT INTO t(s) VALUES ('a'), ('b');
CREATE VIEW v AS SELECT * FROM t;
SQL
dir="$(mktemp -d)"
trap 'rm -rf "${dir}"' EXIT
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_dump" -p "${PG_PORT}" -Fd -j 2 -f "${dir}/dump" "${DB}"
test -f "${dir}/dump/toc.dat"
echo "OK: directory-format dump with jobs=2 wrote toc.dat."
psql_db "${DB}" <<'SQL' >/dev/null
COPY t (id, s) FROM STDIN;
10	x
\.
SQL
set +e
psql_db "${DB}" -c "INSERT INTO t(s) VALUES ('next');" >"${dir}/ins.out" 2>&1
rc=$?
set -e
if [ "${rc}" -eq 0 ]; then
    echo "ERROR: identity sequence did not collide after COPY of an explicit id." >&2
    exit 1
fi
grep -q "duplicate key" "${dir}/ins.out"
echo "OK: COPY of an explicit identity value did not advance the sequence."
psql_db "${DB}" -c "SELECT setval(pg_get_serial_sequence('t','id'), (SELECT max(id) FROM t));" >/dev/null
psql_db "${DB}" -c "INSERT INTO t(s) VALUES ('next');" >/dev/null
echo "OK: setval repaired the sequence."

drop_lab_db "${DB}"
passed
