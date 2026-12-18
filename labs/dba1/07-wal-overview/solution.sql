-- Reference commands for dba1/07 Буферный кеш и журнал.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- ps --ppid "$(sudo head -n 1 $PGDATA/postmaster.pid)" -o pid,command
-- fast:    pg_ctlcluster 16 main stop
-- immediate:
--   pg_ctlcluster 16 main stop -m immediate --skip-systemctl-redirect
-- source build: pg_ctl stop -m fast|immediate
SELECT name, setting FROM pg_settings WHERE name IN ('data_directory','config_file');
