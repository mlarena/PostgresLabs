DO $$
DECLARE
    n int;
BEGIN
    SELECT count(*) INTO n FROM pg_settings WHERE context = 'postmaster' AND name IN
        ('max_connections','shared_buffers','port','wal_level','listen_addresses');
    IF n <> 5 THEN
        RAISE EXCEPTION 'expected 5 postmaster parameters, got %', n;
    END IF;
    IF (SELECT context FROM pg_settings WHERE name = 'work_mem') <> 'user' THEN
        RAISE EXCEPTION 'work_mem must be user-settable';
    END IF;
    IF (SELECT context FROM pg_settings WHERE name = 'autovacuum') <> 'sighup' THEN
        RAISE EXCEPTION 'autovacuum must be sighup';
    END IF;
END $$;
SELECT 'LAB CHECK PASSED' AS result;
