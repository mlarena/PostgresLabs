#!/bin/bash
# Initialize and start a PostgreSQL 16 cluster from a source build.
# Enables data checksums (course practice) and peer/SCRAM authentication.
# Target OS: Debian. Run as root. Console output is ASCII-only.
set -eE

if [ "$(id -u)" -ne 0 ]; then echo "Run as root"; exit 1; fi

PG_PREFIX="${PG_PREFIX:-/opt/postgresql-16}"
PG_MAJOR="${PG_MAJOR:-16}"
PG_DATA="${PG_DATA:-/var/lib/postgresql/${PG_MAJOR}/lab}"
PG_USER="${PG_USER:-postgres}"
PG_GROUP="${PG_GROUP:-postgres}"
PG_PORT="${PG_PORT:-5432}"
PG_LOG="${PG_LOG:-/var/log/postgresql/postgresql-${PG_MAJOR}-lab.log}"
UNIT_NAME="${UNIT_NAME:-postgresql-${PG_MAJOR}-lab.service}"
LOG_FILE="/var/log/pg-lab-init-cluster.log"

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

step "1. Checking binaries"
if [ ! -x "${PG_PREFIX}/bin/initdb" ] || [ ! -x "${PG_PREFIX}/bin/postgres" ]; then
    log "ERROR: ${PG_PREFIX}/bin/initdb not found. Build PostgreSQL 16 first."
    exit 1
fi
log "OK: using ${PG_PREFIX}"

step "2. Creating OS user and group"
if ! getent group "${PG_GROUP}" >/dev/null; then
    groupadd "${PG_GROUP}"
    log "OK: group ${PG_GROUP} created"
else
    log "OK: group ${PG_GROUP} already exists"
fi
if ! id -u "${PG_USER}" >/dev/null 2>&1; then
    useradd -m -s /bin/bash -g "${PG_GROUP}" -d /var/lib/postgresql "${PG_USER}"
    log "OK: user ${PG_USER} created"
else
    log "OK: user ${PG_USER} already exists"
fi

step "3. Preparing directories"
mkdir -p "${PG_DATA}" "$(dirname "${PG_LOG}")"
chown -R "${PG_USER}:${PG_GROUP}" "${PG_DATA}" "$(dirname "${PG_LOG}")"
chmod 700 "${PG_DATA}"
log "OK: PGDATA=${PG_DATA}"

step "4. Initializing the cluster with data checksums"
if [ ! -f "${PG_DATA}/PG_VERSION" ]; then
    # -k is the course requirement: page checksums cannot be toggled cheaply later
    # on a busy cluster, so turn them on at initdb time.
    sudo -u "${PG_USER}" "${PG_PREFIX}/bin/initdb" \
        -D "${PG_DATA}" \
        -U "${PG_USER}" \
        -k \
        -E UTF8 \
        --locale=C \
        --auth-local=peer \
        --auth-host=scram-sha-256
    log "OK: cluster initialized"
else
    log "OK: cluster already exists, initdb skipped"
fi

step "5. Applying a minimal server configuration"
AUTO="${PG_DATA}/postgresql.auto.conf"
sudo -u "${PG_USER}" touch "${AUTO}"
# Keep the instance on localhost. Port is explicit so it can coexist with a package cluster.
grep -q "^port = " "${AUTO}" || echo "port = ${PG_PORT}" >> "${AUTO}"
grep -q "^listen_addresses = " "${AUTO}" || echo "listen_addresses = 'localhost'" >> "${AUTO}"
grep -q "^logging_collector = " "${AUTO}" || echo "logging_collector = on" >> "${AUTO}"
grep -q "^log_directory = " "${AUTO}" || echo "log_directory = 'log'" >> "${AUTO}"
grep -q "^log_filename = " "${AUTO}" || echo "log_filename = 'postgresql.log'" >> "${AUTO}"
chown "${PG_USER}:${PG_GROUP}" "${AUTO}"
log "OK: postgresql.auto.conf updated"

step "6. Installing a profile snippet"
cat > "/etc/profile.d/postgresql-${PG_MAJOR}-lab.sh" <<EOF
export PATH="${PG_PREFIX}/bin:\$PATH"
export PGDATA="${PG_DATA}"
export PGPORT="${PG_PORT}"
export MANPATH="${PG_PREFIX}/share/man:\${MANPATH:-}"
EOF
chmod 644 "/etc/profile.d/postgresql-${PG_MAJOR}-lab.sh"
log "OK: profile snippet installed"

step "7. Creating the systemd unit"
cat > "/lib/systemd/system/${UNIT_NAME}" <<EOF
[Unit]
Description=PostgreSQL ${PG_MAJOR} lab cluster
Documentation=man:postgres(1)
After=network.target

[Service]
Type=notify
User=${PG_USER}
Group=${PG_GROUP}
Environment=PGDATA=${PG_DATA}
ExecStart=${PG_PREFIX}/bin/postgres -D ${PG_DATA}
ExecReload=/bin/kill -HUP \$MAINPID
KillMode=mixed
KillSignal=SIGINT
TimeoutSec=120
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF
log "OK: unit ${UNIT_NAME} written"

step "8. Starting the service"
systemctl daemon-reload
systemctl enable "${UNIT_NAME}"
systemctl restart "${UNIT_NAME}"
for _ in 1 2 3 4 5 6 7 8 9 10; do
    if sudo -u "${PG_USER}" "${PG_PREFIX}/bin/pg_isready" -q -p "${PG_PORT}" -d postgres; then
        break
    fi
    sleep 1
done
if ! sudo -u "${PG_USER}" "${PG_PREFIX}/bin/pg_isready" -q -p "${PG_PORT}" -d postgres; then
    log "ERROR: server did not become ready. See journalctl -u ${UNIT_NAME}"
    exit 1
fi

step "9. Verifying checksums and a trivial query"
sudo -u "${PG_USER}" "${PG_PREFIX}/bin/psql" -X -p "${PG_PORT}" -d postgres -c "SELECT version();"
sudo -u "${PG_USER}" "${PG_PREFIX}/bin/pg_controldata" "${PG_DATA}" | grep -i "checksum" || true
log "=== Done ==="
log "Connect: sudo -u ${PG_USER} ${PG_PREFIX}/bin/psql -p ${PG_PORT}"
log "Status:  systemctl status ${UNIT_NAME}"
log "Stop:    systemctl stop ${UNIT_NAME}"
log "Full log: ${LOG_FILE}"
