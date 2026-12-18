-- Reference commands for dba1/01 Установка и управление сервером.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- Package layout (Debian/Ubuntu):
--   binaries:  /usr/lib/postgresql/16/bin
--   data:      /var/lib/postgresql/16/main
--   config:    /etc/postgresql/16/main/postgresql.conf
--   control:   pg_ctlcluster 16 main {start|stop|restart|reload|status}
-- Source build from this lab:
--   binaries:  /opt/postgresql-16/bin
--   data:      /var/lib/postgresql/16/lab
--   control:   systemctl {start|stop|restart} postgresql-16-lab.service
-- Checksums:
--   initdb -k
--   or, server stopped: pg_checksums --check / --enable -D $PGDATA
SELECT version();
