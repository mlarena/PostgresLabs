-- Safe to run repeatedly. Does not change data except where noted.
DO $$
BEGIN
    IF current_setting('server_version_num')::int < 160000 THEN
        RAISE EXCEPTION 'PostgreSQL 16 is required, got %', current_setting('server_version');
    END IF;
END $$;
SELECT count(*) > 0 AS has_activity FROM pg_stat_activity;
SELECT 'LAB CHECK PASSED' AS result;
