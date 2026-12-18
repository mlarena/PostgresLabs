#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_04_architecture"
trap 'on_lab_error $LINENO' ERR

ver="$(psql_at postgres "SELECT current_setting('server_version_num')::int >= 160000")"
assert_eq "${ver}" "t" "server is PostgreSQL 16"
backends="$(psql_at postgres "SELECT count(*) FROM pg_stat_activity WHERE backend_type = 'client backend'")"
if [ "${backends}" -lt 1 ]; then
    echo "ERROR: no client backend in pg_stat_activity." >&2
    exit 1
fi
echo "OK: postmaster has at least one client backend."
psql_db postgres -c "SELECT backend_type, count(*) FROM pg_stat_activity GROUP BY backend_type ORDER BY 1;"
echo "OK: architecture questions are in README.md; process list is the practical half."

passed
