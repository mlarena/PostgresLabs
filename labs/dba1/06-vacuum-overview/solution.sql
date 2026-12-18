-- Reference commands for dba1/06 Очистка.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- ALTER SYSTEM SET autovacuum = off;  SELECT pg_reload_conf();
-- confirm launcher is gone, then:
CREATE DATABASE lab_vacuum_overview;
-- \c lab_vacuum_overview
-- CREATE TABLE t(n numeric);
-- CREATE INDEX t_n ON t(n);
-- INSERT INTO t SELECT random() FROM generate_series(1,100000);
-- UPDATE t SET n = n WHERE n < 0.5;          -- repeat and watch sizes
-- VACUUM FULL t;
-- UPDATE again, VACUUM (not FULL) after each pass
-- ALTER SYSTEM RESET autovacuum; SELECT pg_reload_conf();
