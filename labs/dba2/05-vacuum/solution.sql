-- Reference commands for dba2/05 Очистка.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- CREATE TABLE ... WITH (autovacuum_enabled = off);
-- SET maintenance_work_mem = '1MB';
-- UPDATE every row; VACUUM (VERBOSE) shows index scans > 1.
-- DELETE 90%; VACUUM does not shrink the file; VACUUM FULL does.
