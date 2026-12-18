-- Reference commands for dba2/17 Обновление сервера.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- Minor upgrade: same catalog version, replace binaries, restart.
-- Major upgrade: pg_dump/restore, pg_upgrade, or logical replication.
-- pg_dumpall --globals-only moves roles and tablespaces, not postgresql.conf.
-- Extensions must be installed on the new major version before restore.
SELECT version();
