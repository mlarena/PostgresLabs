#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_03_wal_archive"
trap 'on_lab_error $LINENO' ERR

ensure_lab_primary
PRIMARY="${LAB_ROOT}/primary"
ARCHIVE="${LAB_ROOT}/wal_archive"
sudo -u "${PG_USER}" mkdir -p "${ARCHIVE}"
sudo -u "${PG_USER}" bash -c "rm -f '${ARCHIVE}'/*"

psql_port "${LAB_PRIMARY_PORT}" postgres -c "ALTER SYSTEM SET archive_mode = on;" >/dev/null
psql_port "${LAB_PRIMARY_PORT}" postgres -c "ALTER SYSTEM SET archive_command = 'test ! -f ${ARCHIVE}/%f && cp %p ${ARCHIVE}/%f';" >/dev/null
stop_lab_postmaster "${PRIMARY}"
start_lab_postmaster "${PRIMARY}"
mode="$(psql_port_at "${LAB_PRIMARY_PORT}" postgres "SHOW archive_mode")"
assert_eq "${mode}" "on" "archive_mode on the lab primary"

psql_port "${LAB_PRIMARY_PORT}" postgres -c "DROP TABLE IF EXISTS lab_archive; CREATE TABLE lab_archive(n int);" >/dev/null
psql_port "${LAB_PRIMARY_PORT}" postgres -c "INSERT INTO lab_archive VALUES (1);" >/dev/null
sudo rm -rf "${LAB_ROOT}/archive-backup"
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_basebackup" -h "${LAB_SOCK}" -p "${LAB_PRIMARY_PORT}" \
    --checkpoint=fast --wal-method=none --pgdata="${LAB_ROOT}/archive-backup"
test -f "${LAB_ROOT}/archive-backup/backup_label"
echo "OK: base backup without WAL was taken."

psql_port "${LAB_PRIMARY_PORT}" postgres -c "INSERT INTO lab_archive VALUES (2);" >/dev/null
psql_port "${LAB_PRIMARY_PORT}" postgres -c "SELECT pg_switch_wal();" >/dev/null
sleep 1
archived="$(psql_port_at "${LAB_PRIMARY_PORT}" postgres "SELECT coalesce(last_archived_wal,'') FROM pg_stat_archiver")"
if [ -z "${archived}" ]; then
    echo "ERROR: no WAL segment was archived." >&2
    exit 1
fi
echo "OK: archived segment ${archived}."

destroy_lab_standby "restored"
sudo -u "${PG_USER}" mv "${LAB_ROOT}/archive-backup" "${LAB_ROOT}/restored"
sudo -u "${PG_USER}" tee -a "${LAB_ROOT}/restored/postgresql.auto.conf" >/dev/null <<EOF
port = ${LAB_STANDBY_PORT}
unix_socket_directories = '${LAB_SOCK}'
restore_command = 'cp ${ARCHIVE}/%f %p'
recovery_target = 'immediate'
recovery_target_action = 'promote'
EOF
sudo -u "${PG_USER}" touch "${LAB_ROOT}/restored/recovery.signal"
start_lab_postmaster "${LAB_ROOT}/restored"
count="$(psql_port_at "${LAB_STANDBY_PORT}" postgres "SELECT count(*) FROM lab_archive")"
assert_eq "${count}" "1" "recovery_target=immediate kept only the backed-up row"
destroy_lab_standby "restored"

psql_port "${LAB_PRIMARY_PORT}" postgres -c "ALTER SYSTEM RESET archive_mode;" >/dev/null
psql_port "${LAB_PRIMARY_PORT}" postgres -c "ALTER SYSTEM RESET archive_command;" >/dev/null
stop_lab_postmaster "${PRIMARY}"
start_lab_postmaster "${PRIMARY}"
passed
