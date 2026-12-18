-- Safe to run repeatedly. Does not change data except where noted.
DO $$
BEGIN
    IF current_setting('server_version_num')::int < 160000 THEN
        RAISE EXCEPTION 'PostgreSQL 16 is required, got %', current_setting('server_version');
    END IF;
END $$;
SELECT name FROM pg_settings WHERE name IN ('recovery_min_apply_delay','hot_standby_feedback','wal_level');
SELECT 'LAB CHECK PASSED' AS result;
