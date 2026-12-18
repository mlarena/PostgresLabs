-- Reference commands for dba3/02 Базовая резервная копия.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- pg_basebackup --checkpoint=fast --format=tar --compress=client-gzip --pgdata=/tmp/lab_base
-- tar members: base.tar.gz, pg_wal.tar.gz, one archive per tablespace, backup_manifest
-- tablespace_map inside base.tar.gz is how the new cluster finds the directory.
SELECT name, setting FROM pg_settings WHERE name IN ('wal_level','max_wal_senders');
