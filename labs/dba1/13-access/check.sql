-- Safe to run repeatedly. Does not change data except where noted.
DO $$
BEGIN
    IF current_setting('server_version_num')::int < 160000 THEN
        RAISE EXCEPTION 'PostgreSQL 16 is required, got %', current_setting('server_version');
    END IF;
END $$;
SELECT rolname FROM pg_roles WHERE rolname IN ('pg_database_owner','pg_read_all_data','postgres') ORDER BY 1;
SELECT 'LAB CHECK PASSED' AS result;
