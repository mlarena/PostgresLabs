#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_14_backup_overview"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" -c "CREATE TABLE t(n int); INSERT INTO t VALUES (1),(2),(3);" >/dev/null
dir="$(mktemp -d)"
trap 'rm -rf "${dir}"' EXIT
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_dump" -p "${PG_PORT}" -Fc -f "${dir}/db.dump" "${DB}"
drop_lab_db "${DB}"
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_restore" -p "${PG_PORT}" -d postgres --create "${dir}/db.dump"
count="$(psql_at "${DB}" "SELECT count(*) FROM t")"
assert_eq "${count}" "3" "restored row count"
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_basebackup" -p "${PG_PORT}" --checkpoint=fast \
    --wal-method=fetch --pgdata="${dir}/base"
test -f "${dir}/base/PG_VERSION"
test -f "${dir}/base/backup_label"
echo "OK: pg_basebackup wrote PG_VERSION and backup_label (copy was not installed)."

drop_lab_db "${DB}"
passed
