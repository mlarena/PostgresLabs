-- Reference commands for dba2/15 Управление расширениями.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

CREATE EXTENSION IF NOT EXISTS pgcrypto;
SELECT extname, extversion FROM pg_extension WHERE extname = 'pgcrypto';
-- Objects of the extension:
SELECT classid::regclass, objid, deptype
FROM pg_depend
WHERE refclassid = 'pg_extension'::regclass
  AND refobjid = (SELECT oid FROM pg_extension WHERE extname = 'pgcrypto')
LIMIT 20;
-- pg_dump -s emits CREATE EXTENSION, not the extension's CREATE FUNCTION.
