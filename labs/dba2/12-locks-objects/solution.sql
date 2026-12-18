-- Reference commands for dba2/12 Блокировки объектов.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- Read Committed PK read: AccessShareLock on the table and its index,
-- ExclusiveLock on the backend virtualxid. No tuple lock.
-- Serializable predicate locks escalate to pages when
-- max_pred_locks_per_relation is tiny, causing false serialization failures.
-- log_lock_waits = on logs waits longer than deadlock_timeout.
