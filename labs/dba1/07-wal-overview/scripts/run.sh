#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_07_wal_overview"
trap 'on_lab_error $LINENO' ERR

data="$(data_dir)"
if [ ! -f "${data}/postmaster.pid" ]; then
    echo "ERROR: ${data}/postmaster.pid is missing; server is not running from this data directory." >&2
    exit 1
fi
ppid="$(head -n 1 "${data}/postmaster.pid")"
echo "postmaster pid=${ppid}"
ps -o pid,command --ppid "${ppid}" || sudo ps -o pid,command --ppid "${ppid}"
n="$(ps -o command --ppid "${ppid}" 2>/dev/null | grep -c -E 'checkpointer|background writer|walwriter' || true)"
if [ "${n}" -lt 3 ]; then
    n="$(sudo ps -o command --ppid "${ppid}" | grep -c -E 'checkpointer|background writer|walwriter' || true)"
fi
if [ "${n}" -lt 3 ]; then
    echo "ERROR: expected checkpointer, background writer and walwriter." >&2
    exit 1
fi
echo "OK: buffer-cache and WAL processes are running."

# fast and immediate restarts are exercised on the disposable lab primary,
# not on the main cluster that may have other sessions.
ensure_lab_primary
LDATA="${LAB_ROOT}/primary"
LOG="${LDATA}/server.log"
lines_before="$(wc -l < "${LOG}")"
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_ctl" -D "${LDATA}" -m fast stop >/dev/null
start_lab_postmaster "${LDATA}"
fast_new="$(tail -n +$((lines_before + 1)) "${LOG}")"
grep -q "checkpoint starting: shutdown" <<< "${fast_new}" || {
    echo "ERROR: fast shutdown did not log a shutdown checkpoint." >&2
    printf '%s\n' "${fast_new}" >&2
    exit 1
}
echo "OK: fast shutdown wrote a shutdown checkpoint."

lines_before="$(wc -l < "${LOG}")"
sudo -u "${PG_USER}" -H "${PG_BIN}/pg_ctl" -D "${LDATA}" -m immediate stop >/dev/null
start_lab_postmaster "${LDATA}"
crash_new="$(tail -n +$((lines_before + 1)) "${LOG}")"
grep -Eq "database system was interrupted|redo starts at" <<< "${crash_new}" || {
    echo "ERROR: immediate shutdown was not followed by crash recovery." >&2
    printf '%s\n' "${crash_new}" >&2
    exit 1
}
echo "OK: immediate shutdown forced crash recovery on start."
passed
