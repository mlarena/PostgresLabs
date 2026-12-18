-- Reference commands for dba1/11 Низкий уровень.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- CREATE UNLOGGED TABLE lab_unlogged(n int) TABLESPACE lab_ts;
-- SELECT pg_relation_filepath('lab_unlogged');  -- look for the _init fork
CREATE TABLE lab_toast(s text);
ALTER TABLE lab_toast ALTER COLUMN s SET STORAGE external;
INSERT INTO lab_toast VALUES ('short'), (repeat('A', 8000));
SELECT reltoastrelid::regclass FROM pg_class WHERE relname = 'lab_toast';
