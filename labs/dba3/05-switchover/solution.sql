-- Reference commands for dba3/05 Переключение на реплику.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- Failover: stop primary -m immediate, then pg_ctlcluster 16 beta promote.
-- The old primary is on the previous timeline. Rebuild it with pg_basebackup
-- from the new primary, or pg_rewind if checksums or wal_log_hints were on
-- and the servers share a common checkpoint.
-- Never start both servers as primary against the same clients.
