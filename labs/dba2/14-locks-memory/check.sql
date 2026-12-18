-- Safe to run repeatedly. Does not change data except where noted.
DO $$
BEGIN
    IF current_setting('server_version_num')::int < 160000 THEN
        RAISE EXCEPTION 'PostgreSQL 16 is required, got %', current_setting('server_version');
    END IF;
END $$;
SELECT COUNT(*) AS buffercache_available FROM pg_available_extensions WHERE name = 'pg_buffercache';
SELECT 'LAB CHECK PASSED' AS result;
