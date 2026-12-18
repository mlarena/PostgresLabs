-- Reference commands for dba1/05 Изоляция и многоверсионность.
-- PostgreSQL 16. Review before running: several statements change the cluster.
-- Run piece by piece. Do not execute a whole file if it contains ALTER SYSTEM
-- or a second-cluster restore.

CREATE TABLE lab_iso(n integer);
INSERT INTO lab_iso VALUES (42);

-- Session A: BEGIN; SELECT * FROM lab_iso;
-- Session B: DELETE FROM lab_iso; COMMIT;
-- Session A on Read Committed sees 0 rows. On REPEATABLE READ it still sees 42.

-- DDL is transactional:
-- Session A: BEGIN; CREATE TABLE lab_iso_ddl(n int); INSERT INTO lab_iso_ddl VALUES (1);
-- Session B: SELECT * FROM lab_iso_ddl;  -- relation does not exist
-- Session A: ROLLBACK;
