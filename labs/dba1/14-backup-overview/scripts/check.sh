#!/bin/bash
# Logical dump roundtrip and a base backup that is NOT restored over PGDATA.
# Console output is ASCII-only.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server

DB="lab_backup_overview"
PSQL=(sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -v ON_ERROR_STOP=1 -p "${PG_PORT}")
WORKDIR="$(mktemp -d)"
trap 'rm -rf "${WORKDIR}"' EXIT

"${PSQL[@]}" -d postgres -c "DROP DATABASE IF EXISTS ${DB};" -c "CREATE DATABASE ${DB};"
"${PSQL[@]}" -d "${DB}" -c "CREATE TABLE t(n int); INSERT INTO t VALUES (1),(2),(3);"

sudo -u "${PG_USER}" -H "${PG_BIN}/pg_dump" -p "${PG_PORT}" --format=custom --file="${WORKDIR}/db.dump" "${DB}"
"${PSQL[@]}" -d postgres -c "DROP DATABASE ${DB};"
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_restore" -p "${PG_PORT}" --dbname=postgres --create "${WORKDIR}/db.dump"
count="$("${PSQL[@]}" -d "${DB}" -At -c "SELECT count(*) FROM t;")"
if [ "${count}" != "3" ]; then
    echo "ERROR: restored table has ${count} rows, expected 3." >&2
    exit 1
fi
echo "OK: pg_dump/pg_restore roundtrip."

if sudo -u "${PG_USER}" -H "${PG_BIN}/pg_basebackup" --help >/dev/null 2>&1; then
    sudo -u "${PG_USER}" -H "${PG_BIN}/pg_basebackup" \
        -p "${PG_PORT}" --checkpoint=fast --pgdata="${WORKDIR}/base" \
        --wal-method=fetch
    if [ ! -f "${WORKDIR}/base/PG_VERSION" ] || [ ! -f "${WORKDIR}/base/backup_label" ]; then
        echo "ERROR: base backup is missing PG_VERSION or backup_label." >&2
        exit 1
    fi
    echo "OK: pg_basebackup wrote a copy under a temp directory (not installed)."
else
    echo "SKIP: pg_basebackup is not on PATH."
fi

"${PSQL[@]}" -d postgres -c "DROP DATABASE IF EXISTS ${DB};"
echo "LAB CHECK PASSED"
