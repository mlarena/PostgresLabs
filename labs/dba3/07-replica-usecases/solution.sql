-- Reference commands for dba3/07 Сценарии использования репликации.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- Cascade: gamma's primary_conninfo points at beta, not alpha.
-- recovery_min_apply_delay delays apply, not receive.
-- After promote of beta, gamma keeps receiving if it was already connected to beta.
-- Logical slot on a physical standby (PG 16): wal_level=logical on the primary
-- before the base backup, then pg_log_standby_snapshot() on the standby.
