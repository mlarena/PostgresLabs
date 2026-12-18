-- Reference commands for dba2/16 Локализация.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- CREATE DATABASE lab_koi8 TEMPLATE template0 ENCODING 'KOI8R' LOCALE 'ru_RU.KOI8-R';
-- SET client_encoding = 'UTF8'; server_encoding stays KOI8R.
-- pg_dump | psql into a UTF8 database recodes on the fly.
SELECT current_setting('server_encoding') AS server_encoding,
       current_setting('lc_time') AS lc_time;
-- SET lc_time = 'C'; SELECT to_char(current_date, 'ID');
