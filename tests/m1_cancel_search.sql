-- Tests for cancel_reservation and search_available_rooms.
-- Everything is rolled back. T4 and T5 raise errors on purpose.
BEGIN;

\echo '--- T1: first 5 available rooms of hotel 1'
SELECT * FROM search_available_rooms(1, '2030-05-01', '2030-05-05') LIMIT 5;

SELECT count(*) AS before_booking
FROM search_available_rooms(1, '2030-05-01', '2030-05-05');

\echo '--- T2: after booking room 1, it is no longer available'
CALL book_room(1, 1, 1, '2030-05-01', '2030-05-05', NULL, NULL) \gset my_
SELECT count(*) AS after_booking
FROM search_available_rooms(1, '2030-05-01', '2030-05-05');

\echo '--- T3: after cancelling, it is available again'
CALL cancel_reservation(:my_p_reservation_id);
SELECT count(*) AS after_cancel
FROM search_available_rooms(1, '2030-05-01', '2030-05-05');

SELECT old_status, new_status FROM reservation_audit
WHERE reservation_id = :my_p_reservation_id ORDER BY audit_id;

\echo '--- T4: cancelling twice (must fail)'
SAVEPOINT s;
CALL cancel_reservation(:my_p_reservation_id);
ROLLBACK TO SAVEPOINT s;

\echo '--- T5: reservation does not exist (must fail)'
CALL cancel_reservation(-1);
ROLLBACK TO SAVEPOINT s;

ROLLBACK;
