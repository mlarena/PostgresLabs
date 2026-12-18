#!/bin/bash
# Course practice: enable data checksums on a stopped cluster.
# Works with the Debian package layout and with a source-built PGDATA.
# Run as root. Console output is ASCII-only.
set -euo pipefail

PG_MAJOR="${PG_MAJOR:-16}"
if [ -n "${PGDATA:-}" ]; then
    DATA_DIR="${PGDATA}"
elif [ -d "/var/lib/postgresql/${PG_MAJOR}/main" ]; then
    DATA_DIR="/var/lib/postgresql/${PG_MAJOR}/main"
else
    DATA_DIR="/var/lib/postgresql/${PG_MAJOR}/lab"
fi

if [ -x "/usr/lib/postgresql/${PG_MAJOR}/bin/pg_checksums" ]; then
    PG_BIN="/usr/lib/postgresql/${PG_MAJOR}/bin"
    STOP_CMD="pg_ctlcluster ${PG_MAJOR} main stop"
    START_CMD="pg_ctlcluster ${PG_MAJOR} main start"
elif [ -x "/opt/postgresql-${PG_MAJOR}/bin/pg_checksums" ]; then
    PG_BIN="/opt/postgresql-${PG_MAJOR}/bin"
    STOP_CMD="systemctl stop postgresql-${PG_MAJOR}-lab.service"
    START_CMD="systemctl start postgresql-${PG_MAJOR}-lab.service"
else
    echo "ERROR: pg_checksums for PostgreSQL ${PG_MAJOR} was not found." >&2
    exit 1
fi

if [ "$(id -u)" -ne 0 ]; then echo "Run as root"; exit 1; fi
if [ ! -f "${DATA_DIR}/PG_VERSION" ]; then
    echo "ERROR: ${DATA_DIR} is not a data directory. Set PGDATA." >&2
    exit 1
fi

echo "Data directory: ${DATA_DIR}"
echo "Stopping the server (required: pg_checksums refuses a running cluster)."
eval "${STOP_CMD}" || true

set +e
"${PG_BIN}/pg_checksums" --check -D "${DATA_DIR}"
check_rc=$?
set -e
if [ "${check_rc}" -eq 0 ]; then
    echo "Checksums are already enabled. Starting the server."
    eval "${START_CMD}"
    exit 0
fi

echo "Enabling data checksums."
"${PG_BIN}/pg_checksums" --enable -D "${DATA_DIR}"
"${PG_BIN}/pg_checksums" --check -D "${DATA_DIR}"
echo "Starting the server."
eval "${START_CMD}"
echo "OK: data checksums are enabled."
