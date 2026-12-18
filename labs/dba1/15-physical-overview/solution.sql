-- Reference commands for dba1/15 Обзор физической репликации.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

SELECT name, setting FROM pg_settings
WHERE name IN (
  'wal_level','synchronous_commit','synchronous_standby_names',
  'max_wal_senders','hot_standby','max_standby_streaming_delay',
  'hot_standby_feedback','cluster_name'
)
ORDER BY name;
-- Replica identity for sync is its cluster_name / application_name.
-- ALTER SYSTEM SET synchronous_standby_names = '"16/replica"';
-- Do not leave this set when the replica is down.
