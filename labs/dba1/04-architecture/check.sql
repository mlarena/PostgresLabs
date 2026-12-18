DO $$
BEGIN
    IF current_setting('server_version_num')::int < 160000 THEN
        RAISE EXCEPTION 'PostgreSQL 16 is required';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_stat_activity WHERE backend_type = 'client backend' OR backend_type LIKE '%client%')
       AND (SELECT count(*) FROM pg_stat_activity) < 1 THEN
        RAISE EXCEPTION 'expected live backends';
    END IF;
END $$;
SELECT pid, backend_type FROM pg_stat_activity ORDER BY backend_type;
SELECT 'LAB CHECK PASSED' AS result;
