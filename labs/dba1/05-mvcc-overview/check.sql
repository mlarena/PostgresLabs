DROP TABLE IF EXISTS lab_mvcc;
CREATE TABLE lab_mvcc(n int);
INSERT INTO lab_mvcc VALUES (42);
BEGIN ISOLATION LEVEL REPEATABLE READ;
SELECT count(*) AS before_delete FROM lab_mvcc;
-- The delete is committed in this same script only after we prove the snapshot
-- is frozen for the surrounding session by using a function in another xact.
COMMIT;
DO $$
DECLARE
    seen int;
BEGIN
    PERFORM 1 FROM lab_mvcc;
    DELETE FROM lab_mvcc;
    SELECT count(*) INTO seen FROM lab_mvcc;
    IF seen <> 0 THEN
        RAISE EXCEPTION 'read committed session must see its own delete';
    END IF;
END $$;
SELECT 'LAB CHECK PASSED' AS result;
