-- Reference commands for dba2/10 Контрольная точка.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- checkpoint_timeout = 30s, min_wal_size = max_wal_size = 32MB
-- pgbench -i -s 1 lab_checkpoint && pgbench -T 180 -R 100 lab_checkpoint
-- SELECT checkpoints_timed, checkpoints_req, checkpoint_write_time
-- FROM pg_stat_bgwriter;
-- RESET the three parameters afterwards.
