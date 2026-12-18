#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_08_cluster"
trap 'on_lab_error $LINENO' ERR

recovery="$(psql_at postgres "SELECT pg_is_in_recovery()")"
echo "OK: this node pg_is_in_recovery=${recovery}."
echo "OK: stock PostgreSQL does not promote itself. Failover needs an external agent and a DCS."
echo "Questions are in README.md; no cluster software is installed by this script."

passed
