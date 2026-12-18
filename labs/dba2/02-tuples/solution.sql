-- Reference commands for dba2/02 Страницы и версии строк.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

CREATE EXTENSION IF NOT EXISTS pageinspect;
-- INSERT; UPDATE; UPDATE; DELETE;
-- heap_page_items(get_raw_page('lab_t', 0)) shows three dead versions.
-- ctid of pg_class: SELECT ctid FROM pg_class WHERE relname = 'pg_class';
-- ON_ERROR_ROLLBACK uses a savepoint, which is a subtransaction id.
