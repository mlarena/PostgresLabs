#!/bin/bash
# Run every check.sql with PostgreSQL 16 on PATH.
# Read-only for almost every topic. Topics whose check.sql creates objects
# are listed in MUTATING and skipped unless RUN_MUTATING=1.
# Console output is ASCII-only.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server

MUTATING="05-mvcc-overview 09-catalog 11-lowlevel 12-monitoring 15-extensions"

fail=0
pass=0
while IFS= read -r file; do
    rel="${file#${ROOT}/}"
    base="$(basename "$(dirname "${file}")")"
    skip=0
    if [ "${RUN_MUTATING:-0}" != "1" ]; then
        for name in ${MUTATING}; do
            if [ "${base}" = "${name}" ]; then
                skip=1
            fi
        done
    fi
    if [ "${skip}" -eq 1 ]; then
        echo "SKIP ${rel}"
        continue
    fi
    if sudo -u "${PG_USER}" -H "${PG_BIN}/psql" -X -v ON_ERROR_STOP=1 \
        -p "${PG_PORT}" -d "${PG_DB}" -f "${file}" >/tmp/pg-lab-check.out 2>/tmp/pg-lab-check.err
    then
        if grep -q "LAB CHECK PASSED" /tmp/pg-lab-check.out; then
            echo "PASS ${rel}"
            pass=$((pass + 1))
        else
            echo "FAIL ${rel} (no LAB CHECK PASSED)"
            fail=$((fail + 1))
        fi
    else
        echo "FAIL ${rel}"
        tail -n 20 /tmp/pg-lab-check.err
        fail=$((fail + 1))
    fi
done < <(find "${ROOT}/labs" -name check.sql | sort)

echo "sql_passed=${pass} sql_failed=${fail}"
echo "Scenario scripts are labs/*/*/scripts/run.sh (not check.sql)."
if [ "${fail}" -ne 0 ]; then
    exit 1
fi
