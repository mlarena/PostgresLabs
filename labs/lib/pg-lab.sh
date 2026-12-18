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
        local from_ls
        from_ls="$(pg_lsclusters --no-header "${PG_MAJOR}" main 2>/dev/null | awk '{print $6}' || true)"
        if [ -n "${from_ls}" ] && [ -d "${from_ls}" ]; then
            printf '%s\n' "${from_ls}"
            return 0
        fi
    fi
    if [ -d "${PG_DATA_DEFAULT}" ]; then
        printf '%s\n' "${PG_DATA_DEFAULT}"
        return 0
    fi
    echo "ERROR: data directory was not found. Set PGDATA." >&2
    return 1
}

# psql against an explicit database. Extra args are passed to psql.
psql_db() {
    local db="$1"
    shift
    detect_pg
    sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -v ON_ERROR_STOP=1 \
        -p "${PG_PORT}" -d "${db}" "$@"
}

psql_at() {
    local db="$1"
    shift
    psql_db "${db}" -At -c "$*"
}

# Disposable database. Caller must drop_lab_db.
make_lab_db() {
    local db="$1"
    psql_db postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = '${db}' AND pid <> pg_backend_pid();" >/dev/null || true
    psql_db postgres -c "DROP DATABASE IF EXISTS ${db};" >/dev/null
    psql_db postgres -c "CREATE DATABASE ${db};" >/dev/null
    echo "OK: database ${db} created"
}

drop_lab_db() {
    local db="$1"
    psql_db postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = '${db}' AND pid <> pg_backend_pid();" >/dev/null || true
    psql_db postgres -c "DROP DATABASE IF EXISTS ${db};" >/dev/null
    echo "OK: database ${db} dropped"
}

on_lab_error() {
    local rc=$?
    echo "ERROR: lab failed at line $1 (exit ${rc})." >&2
    if [ -n "${DB:-}" ]; then
        psql_db postgres -c "SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE datname = '${DB}' AND pid <> pg_backend_pid();" >/dev/null 2>&1 || true
        psql_db postgres -c "DROP DATABASE IF EXISTS ${DB};" >/dev/null 2>&1 || true
        psql_db postgres -c "DROP DATABASE IF EXISTS ${DB}_sub;" >/dev/null 2>&1 || true
        psql_db postgres -c "DROP DATABASE IF EXISTS ${DB}2;" >/dev/null 2>&1 || true
        psql_db postgres -c "DROP TABLESPACE IF EXISTS lab_ts;" >/dev/null 2>&1 || true
        psql_db postgres -c "DROP TABLESPACE IF EXISTS lab_base_ts;" >/dev/null 2>&1 || true
        psql_db postgres -c "DROP ROLE IF EXISTS lab_w1;" >/dev/null 2>&1 || true
        psql_db postgres -c "DROP ROLE IF EXISTS lab_r1;" >/dev/null 2>&1 || true
        psql_db postgres -c "DROP ROLE IF EXISTS lab_writer;" >/dev/null 2>&1 || true
        psql_db postgres -c "DROP ROLE IF EXISTS lab_reader;" >/dev/null 2>&1 || true
    fi
    exit "${rc}"
}

drop_role_if_exists() {
    local role="$1"
    psql_db postgres -c "DROP ROLE IF EXISTS ${role};" >/dev/null
}

reload_conf() {
    psql_db postgres -c "SELECT pg_reload_conf();" >/dev/null
}

reset_system() {
    local name="$1"
    psql_db postgres -c "ALTER SYSTEM RESET ${name};" >/dev/null
}

assert_eq() {
    local got="$1"
    local expected="$2"
    local label="$3"
    if [ "${got}" != "${expected}" ]; then
        echo "ERROR: ${label}: got '${got}', expected '${expected}'." >&2
        exit 1
    fi
    echo "OK: ${label} = ${expected}"
}

passed() {
    echo "LAB CHECK PASSED"
}

# Disposable primary used by replication and WAL-archive labs.
# Never the package/main data directory. Port 55432 by default.
LAB_PRIMARY_PORT="${LAB_PRIMARY_PORT:-55432}"
LAB_STANDBY_PORT="${LAB_STANDBY_PORT:-55433}"
LAB_CASCADE_PORT="${LAB_CASCADE_PORT:-55434}"
LAB_ROOT="${LAB_ROOT:-/var/lib/postgresql/lab-clusters}"
LAB_SOCK="${LAB_ROOT}/sockets"

# psql against one of the disposable lab ports (not the main server).
psql_port() {
    local port="$1" db="$2"
    shift 2
    detect_pg
    sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -v ON_ERROR_STOP=1 \
        -h "${LAB_SOCK}" -p "${port}" -d "${db}" "$@"
}

psql_port_at() {
    local port="$1" db="$2"
    shift 2
    psql_port "${port}" "${db}" -At -c "$*"
}

lab_conninfo() {
    local port="$1" app="$2"
    printf 'host=%s port=%s user=%s application_name=%s' \
        "${LAB_SOCK}" "${port}" "${PG_USER}" "${app}"
}

wait_port() {
    local port="$1"
    local i
    for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
        if sudo -u "${PG_USER}" -H "${PG_BIN}/pg_isready" -q -h "${LAB_SOCK}" -p "${port}" -d postgres; then
            return 0
        fi
        sleep 0.5
    done
    echo "ERROR: server on port ${port} did not become ready." >&2
    return 1
}

start_lab_postmaster() {
    local data="$1"
    detect_pg
    sudo -u "${PG_USER}" -H "${PG_BIN}/pg_ctl" -D "${data}" -l "${data}/server.log" start
    local port
    port="$(awk '/^port = /{print $3}' "${data}/postgresql.auto.conf" | tr -d "'" | head -n 1)"
    if [ -z "${port}" ]; then
        echo "ERROR: cannot determine port from ${data}/postgresql.auto.conf." >&2
        return 1
    fi
    wait_port "${port}"
}

stop_lab_postmaster() {
    local data="$1"
    if [ -f "${data}/postmaster.pid" ]; then
        sudo -u "${PG_USER}" -H "${PG_BIN}/pg_ctl" -D "${data}" -m fast stop || true
    fi
}

# Init a throwaway primary with checksums so pg_rewind is possible later.
ensure_lab_primary() {
    detect_pg
    local data="${LAB_ROOT}/primary"
    sudo -u "${PG_USER}" mkdir -p "${LAB_ROOT}" "${LAB_SOCK}"
    sudo chmod 755 "${LAB_ROOT}"
    if [ -f "${data}/PG_VERSION" ] && sudo -u "${PG_USER}" -H "${PG_BIN}/pg_isready" -q -h "${LAB_SOCK}" -p "${LAB_PRIMARY_PORT}" -d postgres; then
        echo "OK: lab primary already running on port ${LAB_PRIMARY_PORT}."
        return 0
    fi
    if [ ! -f "${data}/PG_VERSION" ]; then
        sudo rm -rf "${data}"
        sudo -u "${PG_USER}" "${PG_BIN}/initdb" -D "${data}" -k -E UTF8 --locale=C \
            --auth-local=peer --auth-host=reject >/dev/null
    fi
    sudo -u "${PG_USER}" touch "${data}/postgresql.auto.conf"
    cat > "${data}/postgresql.auto.conf" <<EOF
port = ${LAB_PRIMARY_PORT}
listen_addresses = 'localhost'
unix_socket_directories = '${LAB_SOCK}'
wal_level = logical
max_wal_senders = 10
max_replication_slots = 10
hot_standby = on
wal_log_hints = on
EOF
    sudo chown "${PG_USER}:${PG_USER}" "${data}/postgresql.auto.conf"
    stop_lab_postmaster "${data}"
    start_lab_postmaster "${data}"
    echo "OK: lab primary is up on port ${LAB_PRIMARY_PORT}, data ${data}."
}

destroy_lab_standby() {
    local name="$1"
    local data="${LAB_ROOT}/${name}"
    stop_lab_postmaster "${data}"
    sudo rm -rf "${data}"
}
