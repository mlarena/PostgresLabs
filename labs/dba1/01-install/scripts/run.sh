#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_01_install"
trap 'on_lab_error $LINENO' ERR

"${PG_BIN}/postgres" --version
if [ ! -x "${PG_BIN}/initdb" ] || [ ! -x "${PG_BIN}/pg_checksums" ]; then
    echo "ERROR: initdb or pg_checksums is missing from ${PG_BIN}." >&2
    exit 1
fi
echo "OK: server tools are present in ${PG_BIN}."
sums="$(psql_at postgres "SHOW data_checksums")"
echo "OK: data_checksums=${sums}."
if [ "${sums}" != "on" ]; then
    echo "NOTE: checksums are off. Enable them on a stopped cluster with scripts/enable-checksums.sh"
fi
echo "Build from source, if you still need to:"
echo "  sudo bash labs/dba1/01-install/scripts/build-make.sh"
echo "  sudo bash labs/dba1/01-install/scripts/init-cluster.sh"

passed
