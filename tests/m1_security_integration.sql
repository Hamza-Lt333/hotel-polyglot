-- Integration test: M1 routines with M2 privileges and RLS.
-- Everything is rolled back. T3, T4, T5 and T6 raise errors on purpose.
BEGIN;

-- Setup (as the superuser): one reservation in hotel 2
CALL book_room(1, 251, 3, '2040-01-01', '2040-01-02', NULL, NULL) \gset other_

SET ROLE staff_h01_a;
SELECT current_user;

\echo '--- T1: staff sees only the reservations of hotel 1 (other_hotels = 0)'
SELECT count(*) AS visible,
       count(*) FILTER (WHERE m.hotel_id <> 1) AS other_hotels
FROM reservation r
JOIN room m ON m.room_id = r.room_id;

\echo '--- T2: full life cycle in the own hotel (must succeed)'
SELECT room_id AS room FROM room
WHERE hotel_id = 1
  AND is_room_available(room_id, current_date, current_date + 1)
ORDER BY room_id LIMIT 1 \gset
CALL book_room(1, :room, 1, current_date, current_date + 1, NULL, NULL) \gset own_
CALL check_in(:own_p_reservation_id);
CALL check_out(:own_p_reservation_id);
SELECT status FROM reservation WHERE reservation_id = :own_p_reservation_id;

\echo '--- T3: booking in another hotel (must fail: row-level security)'
SAVEPOINT s;
CALL book_room(1, 252, 3, '2040-02-01', '2040-02-02', NULL, NULL);
ROLLBACK TO SAVEPOINT s;

\echo '--- T4: check_in on another hotel (must fail)'
CALL check_in(:other_p_reservation_id);
ROLLBACK TO SAVEPOINT s;

\echo '--- T5: check_out on another hotel (must fail)'
CALL check_out(:other_p_reservation_id);
ROLLBACK TO SAVEPOINT s;

\echo '--- T6: direct read of the audit table (must fail: permission denied)'
SELECT count(*) FROM reservation_audit;
ROLLBACK TO SAVEPOINT s;

RESET ROLE;

\echo '--- T7: the trigger logged the staff actions (3 rows)'
SELECT old_status, new_status FROM reservation_audit
WHERE reservation_id = :own_p_reservation_id
ORDER BY audit_id;

ROLLBACK;
