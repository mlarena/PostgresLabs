-- Safe to run repeatedly. Does not change data except where noted.
DO $$
BEGIN
    IF current_setting('server_version_num')::int < 160000 THEN
        RAISE EXCEPTION 'PostgreSQL 16 is required, got %', current_setting('server_version');
    END IF;
END $$;
SELECT name, setting FROM pg_settings WHERE name IN ('wal_level','hot_standby','cluster_name');
SELECT 'LAB CHECK PASSED' AS result;
