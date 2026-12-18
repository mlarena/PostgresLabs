#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_17_upgrade"
trap 'on_lab_error $LINENO' ERR

ver="$(psql_at postgres "SHOW server_version")"
case "${ver}" in
    16.*) echo "OK: server_version=${ver}." ;;
    *) echo "ERROR: expected PostgreSQL 16, got ${ver}." >&2; exit 1 ;;
esac
if [ ! -x "${PG_BIN}/pg_upgrade" ]; then
    echo "ERROR: pg_upgrade is missing from ${PG_BIN}." >&2
    exit 1
fi
echo "OK: pg_upgrade is installed next to the server binaries."
echo "SKIP: a 15->16 dump/restore needs a second cluster. Procedure is in solution.sql."

passed
