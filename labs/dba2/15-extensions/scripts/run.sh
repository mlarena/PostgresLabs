#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_15_extensions"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" -c "CREATE EXTENSION pgcrypto;" >/dev/null
ver="$(psql_at "${DB}" "SELECT extversion FROM pg_extension WHERE extname = 'pgcrypto'")"
if [ -z "${ver}" ]; then
    echo "ERROR: pgcrypto was not recorded in pg_extension." >&2
    exit 1
fi
echo "OK: pgcrypto version ${ver}."
owned="$(psql_at "${DB}" "SELECT count(*) FROM pg_depend WHERE refclassid = 'pg_extension'::regclass AND refobjid = (SELECT oid FROM pg_extension WHERE extname = 'pgcrypto') AND deptype = 'e'")"
if [ "${owned}" -lt 1 ]; then
    echo "ERROR: extension owns no objects." >&2
    exit 1
fi
echo "OK: extension dependency covers ${owned} objects."
dir="$(mktemp -d)"
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_dump" -p "${PG_PORT}" -s -d "${DB}" -f "${dir}/s.sql"
grep -q "CREATE EXTENSION" "${dir}/s.sql"
if grep -q "CREATE FUNCTION public.digest" "${dir}/s.sql"; then
    echo "ERROR: pg_dump emitted the extension function body." >&2
    exit 1
fi
echo "OK: pg_dump emits CREATE EXTENSION and not the extension function."
rm -rf "${dir}"

drop_lab_db "${DB}"
passed
