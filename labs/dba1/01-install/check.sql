-- Safe to run repeatedly. Does not change data except where noted.
DO $$
BEGIN
    IF current_setting('server_version_num')::int < 160000 THEN
        RAISE EXCEPTION 'PostgreSQL 16 is required, got %', current_setting('server_version');
    END IF;
END $$;
SELECT current_setting('data_directory') AS data_directory, current_setting('port') AS port;
SELECT 'LAB CHECK PASSED' AS result;
