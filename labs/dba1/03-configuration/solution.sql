-- Reference commands for dba1/03 Конфигурирование сервера.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

SELECT name, context
FROM pg_settings
WHERE name IN ('max_connections','work_mem','autovacuum','wal_level','log_statement')
ORDER BY name;

-- Broken include file (then fix it and start the server again):
-- echo 'max_connections = 5O' | sudo tee /etc/postgresql/16/main/conf.d/lab-max-connections.conf
SELECT sourcefile, name, setting, applied, error
FROM pg_file_settings
WHERE name = 'max_connections';

-- Session-only value, not stored in the configuration files:
-- PGOPTIONS='-c work_mem=32MB' psql -c 'SHOW work_mem'
