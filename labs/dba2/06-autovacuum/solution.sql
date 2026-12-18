-- Reference commands for dba2/06 Автоочистка.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- ALTER SYSTEM SET autovacuum_vacuum_threshold = 0;
-- ALTER SYSTEM SET autovacuum_vacuum_scale_factor = 0.1;
-- ALTER SYSTEM SET autovacuum_naptime = '1s';
-- threshold = 0 + 0.1 * n_live_tup, so a 5% update does not always fire.
-- RESET all three when done.
