#!/bin/bash
# Walk the lab and verify the result. PostgreSQL 16, Debian.
# ASCII console output only. Does not edit pg_hba.conf or promote a replica.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../../../.." && pwd)"
# shellcheck disable=SC1091
source "${ROOT}/labs/lib/pg-lab.sh"
require_server
DB="lab_08_databases"
trap 'on_lab_error $LINENO' ERR

make_lab_db "${DB}"
psql_db "${DB}" <<'SQL' >/dev/null
CREATE SCHEMA app;
CREATE SCHEMA labuser;
CREATE TABLE labuser.a(s text);
CREATE TABLE app.a(s text);
INSERT INTO labuser.a VALUES ('user');
INSERT INTO app.a VALUES ('app');
SQL
psql_db postgres -c "ALTER DATABASE ${DB} SET search_path = labuser, app, public;" >/dev/null
seen="$(psql_at "${DB}" "SELECT s FROM a")"
assert_eq "${seen}" "user" "search_path prefers labuser"
psql_db postgres -c "ALTER DATABASE ${DB} SET temp_buffers = '32MB';" >/dev/null
tb="$(psql_at "${DB}" "SHOW temp_buffers")"
assert_eq "${tb}" "32MB" "database-level temp_buffers"

drop_lab_db "${DB}"
passed
