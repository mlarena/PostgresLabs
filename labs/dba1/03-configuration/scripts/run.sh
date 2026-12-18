#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_03_configuration"
trap 'on_lab_error $LINENO' ERR

postmaster="$(psql_at postgres "SELECT count(*) FROM pg_settings WHERE context = 'postmaster' AND name IN ('max_connections','shared_buffers','port','wal_level','listen_addresses')")"
assert_eq "${postmaster}" "5" "postmaster parameters present"
work="$(psql_at postgres "SELECT context FROM pg_settings WHERE name = 'work_mem'")"
assert_eq "${work}" "user" "work_mem context"
auto="$(psql_at postgres "SELECT context FROM pg_settings WHERE name = 'autovacuum'")"
assert_eq "${auto}" "sighup" "autovacuum context"

got="$(PGOPTIONS='-c work_mem=32MB' sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -At -p "${PG_PORT}" -d postgres -c 'SHOW work_mem')"
assert_eq "${got}" "32MB" "PGOPTIONS work_mem"
stored="$(psql_at postgres "SHOW work_mem")"
if [ "${stored}" = "32MB" ]; then
    echo "ERROR: work_mem=32MB leaked into the default session." >&2
    exit 1
fi
echo "OK: PGOPTIONS did not change the stored configuration."

# Invalid include is reported by pg_file_settings without a restart.
conf="$(psql_at postgres "SELECT setting FROM pg_settings WHERE name = 'config_file'")"
inc="$(dirname "${conf}")/conf.d"
if [ -d "${inc}" ] && [ -w "${inc}" ]; then
    echo "max_connections = 5O" > "${inc}/lab-broken.conf"
    psql_db postgres -c "SELECT pg_reload_conf();" >/dev/null || true
    err="$(psql_at postgres "SELECT coalesce(error,'') FROM pg_file_settings WHERE name = 'max_connections' AND sourcefile LIKE '%lab-broken.conf'")"
    rm -f "${inc}/lab-broken.conf"
    psql_db postgres -c "SELECT pg_reload_conf();" >/dev/null || true
    if [ -z "${err}" ]; then
        echo "ERROR: pg_file_settings did not report the broken setting." >&2
        exit 1
    fi
    echo "OK: pg_file_settings reported the broken max_connections."
else
    echo "SKIP: conf.d is not writable; file-settings step needs root on the package layout."
fi

passed
