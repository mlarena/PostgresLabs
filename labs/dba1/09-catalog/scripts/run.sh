#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_09_catalog"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" -c "CREATE TEMP TABLE lab_catalog_temp(n int);" >/dev/null || true
# TEMP in -c dies with the session. Use one session.
nsp="$(psql_at "${DB}" "CREATE TEMP TABLE lab_catalog_temp(n int); SELECT nspname FROM pg_namespace n JOIN pg_class c ON c.relnamespace = n.oid WHERE c.relname = 'lab_catalog_temp'")"
case "${nsp}" in
    pg_temp*) echo "OK: temp table lives in ${nsp}." ;;
    *) echo "ERROR: temp namespace is '${nsp}'." >&2; exit 1 ;;
esac
views="$(psql_at "${DB}" "SELECT count(*) FROM information_schema.views WHERE table_schema = 'information_schema'")"
if [ "${views}" -lt 10 ]; then
    echo "ERROR: information_schema.views looks empty (${views})." >&2
    exit 1
fi
echo "OK: information_schema has ${views} views."
relkind="$(psql_at "${DB}" "SELECT relkind FROM pg_class WHERE relname = 'pg_tables'")"
assert_eq "${relkind}" "v" "pg_tables is a view"

drop_lab_db "${DB}"
passed
