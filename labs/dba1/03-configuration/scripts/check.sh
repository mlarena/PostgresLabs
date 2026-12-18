#!/bin/bash
# Show that work_mem from PGOPTIONS does not stick in the server configuration.
# Does not edit postgresql.conf. Console output is ASCII-only.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server

got="$(PGOPTIONS='-c work_mem=32MB' sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -At -p "${PG_PORT}" -d "${PG_DB}" -c 'SHOW work_mem')"
if [ "${got}" != "32MB" ]; then
    echo "ERROR: PGOPTIONS did not set work_mem (got '${got}')." >&2
    exit 1
fi

stored="$(sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -At -p "${PG_PORT}" -d "${PG_DB}" -c 'SHOW work_mem')"
if [ "${stored}" = "32MB" ]; then
    echo "ERROR: work_mem=32MB leaked into the default session. Reset it before retrying." >&2
    exit 1
fi

postmaster="$(sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -At -p "${PG_PORT}" -d "${PG_DB}" -c \
    "SELECT count(*) FROM pg_settings WHERE context = 'postmaster' AND name IN ('max_connections','shared_buffers','port','wal_level')")"
if [ "${postmaster}" != "4" ]; then
    echo "ERROR: expected 4 postmaster parameters, got ${postmaster}." >&2
    exit 1
fi
echo "OK: PGOPTIONS is session-local; postmaster parameters are present."
echo "LAB CHECK PASSED"
