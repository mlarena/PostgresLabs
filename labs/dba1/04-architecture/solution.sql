-- Reference commands for dba1/04 Общее устройство PostgreSQL.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- Oral checkpoint. Answers in comments.
-- 1. Cluster is the data directory. Server is the postmaster and its children.
--    A database is one catalog inside the cluster (directory base/<oid>).
-- 2. postmaster accepts the connection and forks a backend. The backend runs SQL.
-- 3. Parsed plans and the catalog cache are backend-local. Table pages live in
--    shared_buffers, then in the kernel cache, then on disk.
-- 4. Simple query sends the SQL text. Extended query separates Parse, Bind,
--    Execute and allows parameters.
-- 5. Pages hold multiple row versions. Without a snapshot and CLOG you cannot
--    know which versions are visible. Checksums and WAL also matter after a crash.
SELECT backend_type, count(*) FROM pg_stat_activity GROUP BY backend_type ORDER BY 1;
