#!/bin/bash
# Build PostgreSQL 16 from the official tarball with GNU make (DBA1 topic 01).
# Target OS: Debian. Run as root. Console output is ASCII-only.
set -eE

if [ "$(id -u)" -ne 0 ]; then echo "Run as root"; exit 1; fi

PG_VERSION="${PG_VERSION:-16.16}"
PG_PREFIX="${PG_PREFIX:-/opt/postgresql-16}"
SRC_DIR="${SRC_DIR:-/var/lib/postgresql/src}"
TARBALL="postgresql-${PG_VERSION}.tar.gz"
DOWNLOAD_URL="https://ftp.postgresql.org/pub/source/v${PG_VERSION}/${TARBALL}"
LOG_FILE="/var/log/pg-lab-build-make.log"
JOBS="${JOBS:-$(nproc)}"

mkdir -p "$(dirname "${LOG_FILE}")"
exec 3>&1
exec >>"${LOG_FILE}" 2>&1

log() {
    local msg="[$(date '+%Y-%m-%d %H:%M:%S')] $*"
    echo "${msg}"
    echo "${msg}" >&3
}
step() { CURRENT_STEP="$*"; log "=== ${CURRENT_STEP} ==="; }
on_error() {
    local rc=$?
    log "ERROR: step '${CURRENT_STEP}' failed at line $1 (exit code ${rc})"
    echo "---- last output lines ----" >&3
    tail -n 30 "${LOG_FILE}" >&3 || true
    echo "---- end of output ----" >&3
    log "ERROR: full log: ${LOG_FILE}"
    exit "${rc}"
}
CURRENT_STEP="startup"
trap 'on_error ${LINENO}' ERR

step "1. Installing build dependencies"
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y \
    build-essential bison flex pkg-config curl ca-certificates \
    libreadline-dev zlib1g-dev libicu-dev libssl-dev \
    libxml2-dev libxslt1-dev libldap2-dev libkrb5-dev libpam0g-dev \
    libsystemd-dev liblz4-dev libzstd-dev uuid-dev \
    libxml2-utils docbook-xml docbook-xsl xsltproc
log "OK: build dependencies installed"

step "2. Downloading and extracting source code"
mkdir -p "${SRC_DIR}"
cd "${SRC_DIR}"
if [ ! -f "${TARBALL}" ]; then
    curl -fL --retry 3 -o "${TARBALL}" "${DOWNLOAD_URL}"
fi
rm -rf "postgresql-${PG_VERSION}"
tar -xzf "${TARBALL}"
cd "postgresql-${PG_VERSION}"
log "OK: source extracted to ${SRC_DIR}/postgresql-${PG_VERSION}"

step "3. Configuring build (autoconf)"
# Course topic: configure flags, --prefix, --with-pgport, optional features.
# PL/Perl, PL/Python and PL/Tcl stay disabled: their dev packages are not required
# for the certification labs. Enable them later with --with-perl/--with-python/--with-tcl.
./configure \
    --prefix="${PG_PREFIX}" \
    --with-pgport=5432 \
    --with-icu \
    --with-openssl \
    --with-libxml \
    --with-libxslt \
    --with-ldap \
    --with-gssapi \
    --with-pam \
    --with-systemd \
    --with-lz4 \
    --with-zstd \
    --with-uuid=e2fs \
    --without-perl \
    --without-python \
    --without-tcl
log "OK: configured with prefix ${PG_PREFIX}"

step "4. Building (make world)"
make world -j"${JOBS}"
log "OK: build completed"

step "5. Installing (make install-world)"
make install-world
if [ ! -x "${PG_PREFIX}/bin/initdb" ] || [ ! -x "${PG_PREFIX}/bin/postgres" ]; then
    log "ERROR: installation is incomplete"
    exit 1
fi
"${PG_PREFIX}/bin/postgres" --version
"${PG_PREFIX}/bin/pg_config" --configure
log "OK: PostgreSQL ${PG_VERSION} installed to ${PG_PREFIX}"
log "Next: sudo PG_PREFIX=${PG_PREFIX} bash labs/dba1/01-install/scripts/init-cluster.sh"
log "Full log: ${LOG_FILE}"
