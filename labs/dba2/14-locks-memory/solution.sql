-- Reference commands for dba2/14 Блокировки в оперативной памяти.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- DECLARE c CURSOR FOR SELECT * FROM lab_t; FETCH c;
-- pg_buffercache.pinning_backends = 1 for that relation fork.
-- VACUUM skips the pinned page (cleanup lock contention).
-- VACUUM FREEZE waits on BufferPin.
