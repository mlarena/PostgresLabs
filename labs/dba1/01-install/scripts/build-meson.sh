#!/bin/bash
# Build PostgreSQL 16 with Meson/Ninja (DBA1 topic 01, install-meson).
# Meson needs a clean source tree, separate from the autoconf tree.
# Target OS: Debian. Run as root. Console output is ASCII-only.
set -eE

if [ "$(id -u)" -ne 0 ]; then echo "Run as root"; exit 1; fi

PG_VERSION="${PG_VERSION:-16.16}"
PG_PREFIX="${PG_PREFIX:-/opt/postgresql-16}"
SRC_DIR="${SRC_DIR:-/var/lib/postgresql/src}"
TARBALL="postgresql-${PG_VERSION}.tar.gz"
DOWNLOAD_URL="https://ftp.postgresql.org/pub/source/v${PG_VERSION}/${TARBALL}"
PG_SRC="postgresql-${PG_VERSION}-meson"
LOG_FILE="/var/log/pg-lab-build-meson.log"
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
    build-essential meson ninja-build pkg-config curl ca-certificates \
    bison flex python3 \
    libreadline-dev zlib1g-dev libicu-dev libssl-dev \
    libxml2-dev libxslt1-dev libldap2-dev libkrb5-dev libpam0g-dev \
    libsystemd-dev liblz4-dev libzstd-dev uuid-dev \
    libxml2-utils docbook-xml docbook-xsl xsltproc
log "OK: build dependencies installed"

step "2. Downloading and extracting a clean source tree"
mkdir -p "${SRC_DIR}"
cd "${SRC_DIR}"
if [ ! -f "${TARBALL}" ]; then
    curl -fL --retry 3 -o "${TARBALL}" "${DOWNLOAD_URL}"
fi
rm -rf "${PG_SRC}"
mkdir -p "${PG_SRC}"
tar -xzf "${TARBALL}" -C "${PG_SRC}" --strip-components=1
cd "${PG_SRC}"
log "OK: source extracted to ${SRC_DIR}/${PG_SRC}"

step "3. Configuring build (meson setup)"
meson setup build \
    --prefix="${PG_PREFIX}" \
    -Dpgport=5432 \
    -Dicu=enabled \
    -Dssl=openssl \
    -Dlibxml=enabled \
    -Dlibxslt=enabled \
    -Dldap=enabled \
    -Dgssapi=enabled \
    -Dpam=enabled \
    -Dsystemd=enabled \
    -Dlz4=enabled \
    -Dzstd=enabled \
    -Duuid=e2fs \
    -Dplperl=disabled \
    -Dplpython=disabled \
    -Dpltcl=disabled
log "OK: configured with prefix ${PG_PREFIX}"

step "4. Building (ninja world)"
ninja -C build -j"${JOBS}" world
log "OK: build completed"

step "5. Installing (ninja install-world)"
ninja -C build install-world
if [ ! -x "${PG_PREFIX}/bin/initdb" ]; then
    log "ERROR: installation is incomplete"
    exit 1
fi
"${PG_PREFIX}/bin/postgres" --version
log "OK: PostgreSQL ${PG_VERSION} installed to ${PG_PREFIX}"
log "Compare: ${PG_PREFIX}/bin/pg_config --configure"
log "Next: sudo PG_PREFIX=${PG_PREFIX} bash labs/dba1/01-install/scripts/init-cluster.sh"
log "Full log: ${LOG_FILE}"
