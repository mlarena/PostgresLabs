-- Safe to run repeatedly. Does not change data except where noted.
DO $$
BEGIN
    IF current_setting('server_version_num')::int < 160000 THEN
        RAISE EXCEPTION 'PostgreSQL 16 is required, got %', current_setting('server_version');
    END IF;
END $$;
SELECT spcname FROM pg_tablespace WHERE spcname IN ('pg_default','pg_global') ORDER BY 1;
SELECT 'LAB CHECK PASSED' AS result;
