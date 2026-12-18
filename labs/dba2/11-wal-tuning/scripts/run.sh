#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_11_wal_tuning"
trap 'on_lab_error $LINENO' ERR

fpw="$(psql_at postgres "SHOW full_page_writes")"
comp="$(psql_at postgres "SHOW wal_compression")"
echo "OK: full_page_writes=${fpw} wal_compression=${comp}."
if [ "${fpw}" != "on" ]; then
    echo "ERROR: full_page_writes is off. Turn it back on before any other lab." >&2
    exit 1
fi
echo "OK: full_page_writes is on. Do not leave it off after the comparison in solution.sql."

passed
