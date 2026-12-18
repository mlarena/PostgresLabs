-- Reference commands for dba2/11 Настройка журнала.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- Compare WAL between two LSNs with pg_get_wal_stats.
-- full_page_writes=off removes most FPI bytes and is unsafe on power loss.
-- wal_compression shrinks FPI (fpi_size), not the whole record stream.
-- ALTER SYSTEM RESET full_page_writes; ALTER SYSTEM RESET wal_compression;
