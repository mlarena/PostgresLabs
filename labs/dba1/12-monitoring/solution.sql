-- Reference commands for dba1/12 Мониторинг.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

CREATE TABLE lab_stat(n int);
INSERT INTO lab_stat SELECT 1 FROM generate_series(1,1000);
DELETE FROM lab_stat;
SELECT n_tup_ins, n_tup_del, n_live_tup, n_dead_tup
FROM pg_stat_all_tables WHERE relid = 'lab_stat'::regclass;
VACUUM lab_stat;
-- deadlock: two sessions, two rows, opposite update order
-- pg_stat_statements needs shared_preload_libraries and a restart
