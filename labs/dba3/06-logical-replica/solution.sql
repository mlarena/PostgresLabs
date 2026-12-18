-- Reference commands for dba3/06 Логическая репликация.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- Publication on the source, subscription on the target.
-- Same-server subscription: create the logical slot first, create_slot=false.
-- Large transaction: logical_decoding_work_mem spill vs streaming=on.
-- Replica identity default is the primary key. Without it UPDATE/DELETE fail.
SELECT name, setting FROM pg_settings WHERE name = 'wal_level';
