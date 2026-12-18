-- Reference commands for dba1/13 Управление доступом.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

CREATE DATABASE lab_access;
-- \c lab_access
-- CREATE USER writer; CREATE USER reader;
-- REVOKE ALL ON SCHEMA public FROM PUBLIC;
-- GRANT ALL ON SCHEMA public TO writer;
-- GRANT USAGE ON SCHEMA public TO reader;
-- ALTER DEFAULT PRIVILEGES FOR ROLE writer IN SCHEMA public
--   GRANT SELECT ON TABLES TO reader;
-- CREATE ROLE w1 LOGIN IN ROLE writer;
-- CREATE ROLE r1 LOGIN IN ROLE reader;
