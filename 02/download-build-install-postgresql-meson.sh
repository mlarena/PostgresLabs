#!/bin/bash
set -eE

if [ "$(id -u)" -ne 0 ]; then echo "Run as root"; exit 1; fi

# --- Configuration ---
PG_VERSION="19rc2"
PG_PREFIX="/opt/postgresql-19"
SRC_DIR="/psg_build"
TARBALL="postgresql-${PG_VERSION}.tar.gz"
DOWNLOAD_URL="https://ftp.postgresql.org/pub/source/v${PG_VERSION}/${TARBALL}"
# Meson requires a clean source tree (no in-place ./configure build inside),
# so extract to a separate directory, different from the autoconf build tree.
PG_SRC="postgresql-${PG_VERSION}-meson"
LOG_FILE="/var/log/download-build-install-postgresql-meson.log"

# --- Logging setup ---
# All command output is written to the log file;
# only status messages and errors are shown on the screen.
mkdir -p "$(dirname "${LOG_FILE}")"
exec 3>&1
exec >>"${LOG_FILE}" 2>&1

# Write a status message to the screen and to the log file.
log() {
    local msg="[$(date '+%Y-%m-%d %H:%M:%S')] $*"
    echo "${msg}"
    echo "${msg}" >&3
}

# Mark the beginning of a step.
step() {
    CURRENT_STEP="$*"
    log "=== ${CURRENT_STEP} ==="
}

# Error handler: report the failed step on screen and in the log file.
on_error() {
    local rc=$?
    local last_lines
    last_lines="$(tail -n 30 "${LOG_FILE}")"
    log "ERROR: step '${CURRENT_STEP}' failed at line $1 (exit code ${rc})"
    echo "---- last output lines ----" >&3
    echo "${last_lines}" >&3
    echo "---- end of output ----" >&3
    log "ERROR: full log: ${LOG_FILE}"
    exit "${rc}"
}
CURRENT_STEP="startup"
trap 'on_error ${LINENO}' ERR

step "1. Installing build dependencies"
apt update
apt install -y build-essential meson ninja-build curl sudo bison flex pkg-config perl python3 \
    libreadline-dev zlib1g-dev

# Extra dependencies for the extended build (same feature set as the autoconf build).
apt install -y \
    libicu-dev \
    libssl-dev \
    libxml2-dev \
    libxslt1-dev \
    libldap2-dev \
    libkrb5-dev \
    libpam0g-dev \
    libsystemd-dev \
    libselinux1-dev \
    liblz4-dev \
    libzstd-dev \
    llvm-dev \
    clang \
    libxml2-utils \
    docbook-xml \
    docbook-xsl \
    xsltproc
log "OK: build dependencies installed"

step "2. Downloading and extracting source code"
mkdir -p "${SRC_DIR}"
cd "${SRC_DIR}"

if [ ! -f "${TARBALL}" ]; then
    curl -LO "${DOWNLOAD_URL}"
fi

# Remove the previously extracted source tree, if any, and extract
# into a dedicated directory with the top-level folder stripped.
rm -rf "${PG_SRC}"
mkdir -p "${PG_SRC}"
tar -xzf "${TARBALL}" -C "${PG_SRC}" --strip-components=1
cd "${PG_SRC}"
log "OK: source code extracted to ${SRC_DIR}/${PG_SRC}"

step "3. Configuring build (meson setup)"
# Options mirror the autoconf feature flags of the make build:
# --with-icu/openssl/libxml/libxslt/ldap/gssapi/pam/systemd/selinux/lz4/zstd/llvm
# and --without-perl/python/tcl. -Dssl=openssl selects the SSL library.
meson setup build \
    --prefix="${PG_PREFIX}" \
    -Dicu=enabled \
    -Dssl=openssl \
    -Dlibxml=enabled \
    -Dlibxslt=enabled \
    -Dldap=enabled \
    -Dgssapi=enabled \
    -Dpam=enabled \
    -Dsystemd=enabled \
    -Dselinux=enabled \
    -Dlz4=enabled \
    -Dzstd=enabled \
    -Dllvm=enabled \
    -Dplperl=disabled \
    -Dplpython=disabled \
    -Dpltcl=disabled
log "OK: build configured with prefix ${PG_PREFIX}"

step "4. Building with ninja world (this may take a while)"
# 'ninja world' is the meson equivalent of 'make world':
# it builds the server, contrib and the documentation.
ninja -C build -j"$(nproc)" world
log "OK: build completed"

step "5. Installing"
# 'ninja install-world' is the meson equivalent of 'make install-world'.
ninja -C build install-world

# Verify that the installation is complete.
if [ ! -x "${PG_PREFIX}/bin/initdb" ]; then
    log "ERROR: ${PG_PREFIX}/bin/initdb not found, installation is incomplete"
    exit 1
fi
log "OK: PostgreSQL ${PG_VERSION} installed to ${PG_PREFIX}"

log "=== Done ==="
log "Binaries are located in ${PG_PREFIX}/bin"
log "Next step: run init-start-postgresql-cluster.sh to initialize and start the database cluster"
log "Full log saved to ${LOG_FILE}"
