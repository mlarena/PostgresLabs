-- Reference commands for dba2/08 Буферный кеш.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

CREATE EXTENSION IF NOT EXISTS pg_buffercache;
-- pages on disk: pg_relation_size(rel, fork) / current_setting('block_size')::int
-- buffers: pg_buffercache.relforknumber 0 main, 1 fsm, 2 vm
-- CHECKPOINT clears isdirty.
-- pg_prewarm in shared_preload_libraries restores buffers after restart.
