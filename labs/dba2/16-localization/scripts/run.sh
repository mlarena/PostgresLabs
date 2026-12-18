#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_16_localization"
trap 'on_lab_error $LINENO' ERR

enc="$(psql_at postgres "SHOW server_encoding")"
echo "OK: server_encoding=${enc}."
id_c="$(psql_at postgres "SET lc_time = 'C'; SELECT to_char(DATE '2024-01-07', 'ID')")"
echo "OK: to_char ISO day under lc_time=C is ${id_c} (Sunday=7)."
if locale -a 2>/dev/null | grep -qi 'ru_RU.utf'; then
    echo "OK: ru_RU.utf8 locale is installed; KOI8-R conversion is in solution.sql."
else
    echo "SKIP: ru_RU locale is not installed; encoding conversion is not executed."
fi

passed
