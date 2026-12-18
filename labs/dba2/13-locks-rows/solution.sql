-- Reference commands for dba2/13 Блокировки строк.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

-- Three updates of one row: the first holds the tuple lock, the others wait
-- on the lock holder's transactionid.
-- A single-statement UPDATE cannot deadlock with another single-statement
-- UPDATE: each statement is its own transaction and releases locks at the end.
-- Two explicit transactions updating rows in opposite order can deadlock.
