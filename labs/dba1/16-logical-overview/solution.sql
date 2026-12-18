-- Reference commands for dba1/16 Обзор логической репликации.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- wal_level must be logical (restart).
-- CREATE PUBLICATION lab_pub FOR TABLE lab_t;
-- SELECT pg_create_logical_replication_slot('lab_slot','pgoutput');
-- CREATE SUBSCRIPTION lab_sub CONNECTION '...' PUBLICATION lab_pub
--   WITH (slot_name = lab_slot, create_slot = false, copy_data = true);
-- Two-way: copy_data = false, origin = none, otherwise the loop never ends.
SELECT name, setting FROM pg_settings WHERE name = 'wal_level';
