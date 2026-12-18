-- Reference commands for dba2/01 Изоляция.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- Phantom on read committed: session A selects an empty table and keeps
-- the transaction open; session B inserts and commits; session A selects again
-- and sees the new row.
-- Repeatable read snapshot starts at the first statement, not at BEGIN.
-- BEGIN; DROP TABLE lab_t; ROLLBACK;  -- table is still there
