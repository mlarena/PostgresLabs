#!/bin/bash
# Roles, schema privileges and ALTER DEFAULT PRIVILEGES.
# Console output is ASCII-only.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server

DB="lab_access"
PSQL=(sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -v ON_ERROR_STOP=1 -p "${PG_PORT}")

"${PSQL[@]}" -d postgres <<SQL
DROP DATABASE IF EXISTS ${DB};
DROP ROLE IF EXISTS w1;
DROP ROLE IF EXISTS r1;
DROP ROLE IF EXISTS writer;
DROP ROLE IF EXISTS reader;
CREATE DATABASE ${DB};
SQL

"${PSQL[@]}" -d "${DB}" <<'SQL'
CREATE USER writer;
CREATE USER reader;
REVOKE ALL ON SCHEMA public FROM PUBLIC;
GRANT ALL ON SCHEMA public TO writer;
GRANT USAGE ON SCHEMA public TO reader;
ALTER DEFAULT PRIVILEGES FOR ROLE writer IN SCHEMA public
    GRANT SELECT ON TABLES TO reader;
CREATE ROLE w1 LOGIN IN ROLE writer;
CREATE ROLE r1 LOGIN IN ROLE reader;
GRANT w1 TO postgres;
GRANT r1 TO postgres;
SET ROLE writer;
CREATE TABLE t(n integer);
RESET ROLE;
SQL

# SET ROLE drops superuser bypass, so the GRANT/REVOKE checks are real.
"${PSQL[@]}" -d "${DB}" <<'SQL'
SET ROLE w1;
INSERT INTO t VALUES (42);
RESET ROLE;
SET ROLE r1;
SELECT count(*) FROM t;
RESET ROLE;
SQL

set +e
out="$("${PSQL[@]}" -d "${DB}" -c "SET ROLE r1; UPDATE t SET n = n + 1;" 2>&1)"
rc=$?
set -e
if [ "${rc}" -eq 0 ]; then
    echo "ERROR: reader role was allowed to UPDATE." >&2
    exit 1
fi
if ! printf '%s' "${out}" | grep -q "permission denied"; then
    echo "ERROR: expected permission denied, got:" >&2
    printf '%s\n' "${out}" >&2
    exit 1
fi
echo "OK: writer member can insert, reader member cannot update."

"${PSQL[@]}" -d postgres <<SQL
DROP DATABASE IF EXISTS ${DB};
DROP ROLE IF EXISTS w1;
DROP ROLE IF EXISTS r1;
DROP ROLE IF EXISTS writer;
DROP ROLE IF EXISTS reader;
SQL
echo "LAB CHECK PASSED"
