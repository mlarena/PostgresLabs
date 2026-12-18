#!/bin/bash
# Shared helpers for PostgresLabs. Source this file; do not execute it.
# Console messages are ASCII-only.

if [ -n "${PG_LAB_LIB_LOADED:-}" ]; then
    return 0 2>/dev/null || exit 0
fi
PG_LAB_LIB_LOADED=1

set -euo pipefail

PG_MAJOR="${PG_MAJOR:-16}"
PG_PORT="${PG_PORT:-5432}"
PG_USER="${PG_USER:-postgres}"
PG_DB="${PG_DB:-postgres}"
PG_PREFIX="${PG_PREFIX:-}"

detect_pg() {
    if [ -n "${PG_PREFIX}" ] && [ -x "${PG_PREFIX}/bin/psql" ]; then
        PG_BIN="${PG_PREFIX}/bin"
        PG_MODE="source"
        PG_DATA_DEFAULT="${PG_DATA:-/var/lib/postgresql/${PG_MAJOR}/lab}"
        PG_CONF_DIR="${PG_CONF_DIR:-${PG_DATA_DEFAULT}}"
    elif [ -x "/usr/lib/postgresql/${PG_MAJOR}/bin/psql" ]; then
        PG_BIN="/usr/lib/postgresql/${PG_MAJOR}/bin"
        PG_MODE="package"
        PG_DATA_DEFAULT="${PG_DATA:-/var/lib/postgresql/${PG_MAJOR}/main}"
        PG_CONF_DIR="${PG_CONF_DIR:-/etc/postgresql/${PG_MAJOR}/main}"
    elif [ -x "/opt/postgresql-${PG_MAJOR}/bin/psql" ]; then
        PG_PREFIX="/opt/postgresql-${PG_MAJOR}"
        PG_BIN="${PG_PREFIX}/bin"
        PG_MODE="source"
        PG_DATA_DEFAULT="${PG_DATA:-/var/lib/postgresql/${PG_MAJOR}/lab}"
        PG_CONF_DIR="${PG_CONF_DIR:-${PG_DATA_DEFAULT}}"
    else
        echo "ERROR: PostgreSQL ${PG_MAJOR} binaries were not found." >&2
        echo "Install the Debian package or run labs/dba1/01-install first." >&2
        exit 1
    fi
    export PATH="${PG_BIN}:${PATH}"
    export PG_BIN PG_MODE PG_DATA_DEFAULT PG_CONF_DIR PG_PREFIX
}

require_root() {
    if [ "$(id -u)" -ne 0 ]; then
        echo "ERROR: run this script as root." >&2
        exit 1
    fi
}

require_not_root() {
    if [ "$(id -u)" -eq 0 ]; then
        echo "ERROR: run this script as the database OS user, not root." >&2
        exit 1
    fi
}

lab_banner() {
    printf '\n==== %s ====\n' "$*"
}

require_server() {
    detect_pg
    if ! pg_isready -q -p "${PG_PORT}" -d "${PG_DB}"; then
        echo "ERROR: PostgreSQL is not accepting connections on port ${PG_PORT}." >&2
        echo "Start the package cluster (pg_ctlcluster ${PG_MAJOR} main start)" >&2
        echo "or the source cluster (labs/dba1/01-install/scripts/init-cluster.sh)." >&2
        exit 1
    fi
}

psql_as_postgres() {
    detect_pg
    sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -v ON_ERROR_STOP=1 \
        -p "${PG_PORT}" -d "${PG_DB}" "$@"
}

psql_file() {
    local file="$1"
    shift || true
    psql_as_postgres -f "${file}" "$@"
}

data_dir() {
    detect_pg
    if [ "${PG_MODE}" = "package" ] && command -v pg_lsclusters >/dev/null 2>&1; then
        pg_lsclusters --no-header "${PG_MAJOR}" main 2>/dev/null | awk '{print $6}' || true
    fi
    if [ -d "${PG_DATA_DEFAULT}" ]; then
        printf '%s\n' "${PG_DATA_DEFAULT}"
    fi
}
