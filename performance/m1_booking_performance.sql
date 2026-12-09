-- M1 performance study: booking routines on 1,000,000 reservations.
-- Run as a file. Studies 1 and 2 only read. Study 3 changes data
-- inside a transaction and rolls it back.
\echo '=== Study 1: the availability check, room 100, free period ==='
EXPLAIN (ANALYZE, BUFFERS)
SELECT 1 FROM reservation
WHERE room_id = 100
  AND status <> 'cancelled'
  AND daterange(check_in, check_out) && daterange('2030-01-01', '2030-01-05');

\echo '=== Study 1b: same query on a busy period (2024, 14 days), room 100 ==='
EXPLAIN (ANALYZE, BUFFERS)
SELECT 1 FROM reservation
WHERE room_id = 100
  AND status <> 'cancelled'
  AND daterange(check_in, check_out) && daterange('2024-01-01', '2024-01-15');

\echo '=== Study 2: search_available_rooms for hotel 1 (250 rooms) ==='
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM search_available_rooms(1, '2030-05-01', '2030-05-05');

\echo '=== Study 3a: 10,000 status updates WITH the audit trigger ==='
BEGIN;
EXPLAIN (ANALYZE, BUFFERS)
UPDATE reservation SET status = 'cancelled'
WHERE reservation_id IN (SELECT reservation_id FROM reservation
                         WHERE status = 'confirmed' ORDER BY reservation_id LIMIT 10000);
ROLLBACK;

\echo '=== Study 3b: the same updates WITHOUT the trigger ==='
BEGIN;
ALTER TABLE reservation DISABLE TRIGGER trg_reservation_audit;
EXPLAIN (ANALYZE, BUFFERS)
UPDATE reservation SET status = 'cancelled'
WHERE reservation_id IN (SELECT reservation_id FROM reservation
                         WHERE status = 'confirmed' ORDER BY reservation_id LIMIT 10000);
ROLLBACK;

\echo '=== Check: the trigger is enabled again and the audit table is empty ==='
SELECT tgname, tgenabled FROM pg_trigger WHERE tgname = 'trg_reservation_audit';
SELECT count(*) AS audit_rows FROM reservation_audit;
