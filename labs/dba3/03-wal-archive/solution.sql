-- Reference commands for dba3/03 Архив журналов предзаписи.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- archive_command = 'test ! -f /var/lib/postgresql/wal_archive/%f && cp %p /var/lib/postgresql/wal_archive/%f'
-- archive_mode = on needs a restart.
-- restore_command = 'cp /var/lib/postgresql/wal_archive/%f %p'
-- recovery_target = 'immediate' stops at the backup's consistent point.
-- Turn archive_mode off when the exercise is finished.
SELECT * FROM pg_stat_archiver;
