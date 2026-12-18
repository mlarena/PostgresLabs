-- Reference commands for dba1/14 Резервное копирование, обзор.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- pg_dump -Fc -f /tmp/lab_backup.dump --create lab_backup
-- drop and restore into a NEW database name when practising the format
-- pg_basebackup --checkpoint=fast --pgdata=/tmp/lab_basebackup
-- backup_label is inside that directory; with --wal-method=none the copy
-- is not enough to start a server unless WAL is supplied separately.
SELECT name, setting FROM pg_settings
WHERE name IN ('wal_level','max_wal_senders','data_directory');
