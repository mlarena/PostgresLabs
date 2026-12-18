-- Fact check for psql course topic. Does not read ~/.psqlrc.
SELECT current_setting('server_version_num')::int >= 160000 AS pg16;
DO $$
BEGIN
    IF current_setting('server_version_num')::int < 160000 THEN
        RAISE EXCEPTION 'PostgreSQL 16 is required';
    END IF;
END $$;
SELECT 'LAB CHECK PASSED' AS result;
