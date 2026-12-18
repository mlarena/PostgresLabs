#!/bin/bash
# Hardened source build of PostgreSQL 16 (DBA1 topic 01, security-oriented).
# Installs side by side with the full build so the two prefixes can be compared.
# Does not enable LLVM/JIT and does not build procedural languages.
# Target OS: Debian. Run as root. Console output is ASCII-only.
set -eE

if [ "$(id -u)" -ne 0 ]; then echo "Run as root"; exit 1; fi

PG_VERSION="${PG_VERSION:-16.16}"
PG_PREFIX="${PG_PREFIX:-/opt/postgresql-16-secure}"
SRC_DIR="${SRC_DIR:-/var/lib/postgresql/src}"
TARBALL="postgresql-${PG_VERSION}.tar.gz"
DOWNLOAD_URL="https://ftp.postgresql.org/pub/source/v${PG_VERSION}/${TARBALL}"
PG_SRC="postgresql-${PG_VERSION}-secure"
LOG_FILE="/var/log/pg-lab-build-secure.log"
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
    libsystemd-dev liblz4-dev libzstd-dev uuid-dev
log "OK: build dependencies installed"

step "2. Extracting a clean source tree"
mkdir -p "${SRC_DIR}"
cd "${SRC_DIR}"
if [ ! -f "${TARBALL}" ]; then
    curl -fL --retry 3 -o "${TARBALL}" "${DOWNLOAD_URL}"
fi
rm -rf "${PG_SRC}"
mkdir -p "${PG_SRC}"
tar -xzf "${TARBALL}" -C "${PG_SRC}" --strip-components=1
cd "${PG_SRC}"
make distclean >/dev/null 2>&1 || true
log "OK: source extracted to ${SRC_DIR}/${PG_SRC}"

step "3. Configuring a hardened build"
# Hardening flags used by Debian-like builds, without LTO (simpler to debug).
export CFLAGS="-O2 -g -fstack-protector-strong -fstack-clash-protection -fcf-protection -D_FORTIFY_SOURCE=2 -fPIE"
export LDFLAGS="-Wl,-z,relro -Wl,-z,now -pie"
./configure \
    --prefix="${PG_PREFIX}" \
    --with-pgport=5432 \
    --enable-debug \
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
    --without-llvm \
    --without-perl \
    --without-python \
    --without-tcl
log "OK: hardened build configured with prefix ${PG_PREFIX}"

step "4. Building server and contrib"
make -j"${JOBS}"
make -C contrib -j"${JOBS}"
log "OK: build completed"

step "5. Installing"
make install
make -C contrib install
if [ ! -x "${PG_PREFIX}/bin/initdb" ]; then
    log "ERROR: installation is incomplete"
    exit 1
fi
"${PG_PREFIX}/bin/postgres" --version
log "Hardening check (look for PIE and BIND_NOW):"
file "${PG_PREFIX}/bin/postgres" || true
( command -v readelf >/dev/null && readelf -d "${PG_PREFIX}/bin/postgres" | grep -E 'BIND_NOW|FLAGS' ) || true
log "OK: PostgreSQL ${PG_VERSION} secure build installed to ${PG_PREFIX}"
log "Init a separate data directory, do not share PGDATA with another build:"
log "  sudo PG_PREFIX=${PG_PREFIX} PG_DATA=/var/lib/postgresql/16/secure PG_PORT=5435 bash labs/dba1/01-install/scripts/init-cluster.sh"
log "Full log: ${LOG_FILE}"
