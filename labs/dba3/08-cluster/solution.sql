-- Reference commands for dba3/08 Кластерные технологии, обзор.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- A streaming replica does not detect that the primary is dead and does not
-- promote itself. Something outside the database must hold a lock in a DCS,
-- run the promote, and move the connection endpoint.
-- Split-brain is two primaries accepting writes. Lag is one primary and a
-- late replica. Fencing exists to prevent the first, not the second.
SELECT name, setting FROM pg_settings
WHERE name IN ('wal_level','hot_standby','cluster_name');
