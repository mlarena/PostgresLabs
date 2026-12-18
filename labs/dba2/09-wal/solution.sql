-- Reference commands for dba2/09 Журнал предзаписи.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

CREATE EXTENSION IF NOT EXISTS pg_walinspect;
-- SELECT pg_current_wal_insert_lsn();
-- size: end_lsn - start_lsn
-- SELECT resource_manager, record_type FROM pg_get_wal_records_info(start, "end");
-- crash: sudo kill -QUIT $(head -n 1 $PGDATA/postmaster.pid)
-- committed rows survive, the open transaction is rolled back during recovery.
