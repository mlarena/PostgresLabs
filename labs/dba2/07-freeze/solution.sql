-- Reference commands for dba2/07 Заморозка.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- COPY lab_t FROM STDIN WITH (FREEZE);
-- Frozen rows have the frozen hint bits set and remain visible even to a
-- snapshot taken before the load. That is a documented exception.
-- autovacuum_freeze_max_age forces a vacuum despite autovacuum=off.
-- Do not lower it on a cluster you cannot rebuild.
