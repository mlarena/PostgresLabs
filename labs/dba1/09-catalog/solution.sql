-- Reference commands for dba1/09 Системный каталог.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- \d pg_class
-- \d+ pg_tables
CREATE TEMP TABLE lab_catalog_temp(n int);
SELECT nspname FROM pg_namespace WHERE nspname LIKE 'pg_temp%';
SELECT table_name FROM information_schema.views
WHERE table_schema = 'information_schema' ORDER BY 1;
-- \set ECHO_HIDDEN on
-- \d+ pg_views
