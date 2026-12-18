#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_13_access"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db postgres -c "DROP ROLE IF EXISTS lab_w1; DROP ROLE IF EXISTS lab_r1; DROP ROLE IF EXISTS lab_writer; DROP ROLE IF EXISTS lab_reader;" >/dev/null || true
psql_db "${DB}" <<'SQL' >/dev/null
CREATE USER lab_writer;
CREATE USER lab_reader;
REVOKE CREATE ON SCHEMA public FROM PUBLIC;
GRANT ALL ON SCHEMA public TO lab_writer;
GRANT USAGE ON SCHEMA public TO lab_reader;
ALTER DEFAULT PRIVILEGES FOR ROLE lab_writer IN SCHEMA public GRANT SELECT ON TABLES TO lab_reader;
CREATE ROLE lab_w1 LOGIN IN ROLE lab_writer;
CREATE ROLE lab_r1 LOGIN IN ROLE lab_reader;
GRANT lab_w1 TO postgres;
GRANT lab_r1 TO postgres;
SET ROLE lab_writer;
CREATE TABLE t(n integer);
RESET ROLE;
SQL
psql_db "${DB}" -c "SET ROLE lab_w1; INSERT INTO t VALUES (42);" >/dev/null
set +e
out="$(psql_db "${DB}" -c "SET ROLE lab_r1; UPDATE t SET n = n + 1;" 2>&1)"
rc=$?
set -e
if [ "${rc}" -eq 0 ]; then
    echo "ERROR: reader updated the table." >&2
    exit 1
fi
printf '%s' "${out}" | grep -q "permission denied"
echo "OK: writer member inserts, reader member is denied UPDATE."
psql_db postgres -c "DROP ROLE IF EXISTS lab_w1; DROP ROLE IF EXISTS lab_r1; DROP ROLE IF EXISTS lab_writer; DROP ROLE IF EXISTS lab_reader;" >/dev/null

drop_lab_db "${DB}"
passed
