-- Reference commands for dba1/08 Базы данных и схемы.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

CREATE DATABASE lab_databases;
-- \c lab_databases
-- SELECT pg_database_size(current_database());
-- CREATE SCHEMA app;
-- CREATE SCHEMA AUTHORIZATION CURRENT_USER;
-- search_path: user schema, app, public
-- ALTER DATABASE lab_databases SET temp_buffers = '32MB';
-- reconnect, SHOW temp_buffers;  \drds
