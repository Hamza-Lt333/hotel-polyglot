-- Tests for the booking life cycle. Everything is rolled back.
-- T1 and T3 raise errors on purpose.
BEGIN;

-- pick a room of hotel 1 that is free today
SELECT room_id AS room FROM room
WHERE hotel_id = 1
  AND is_room_available(room_id, current_date, current_date + 1)
ORDER BY room_id LIMIT 1 \gset

CALL book_room(1, :room, 1, current_date, current_date + 1, NULL, NULL);
SELECT currval(pg_get_serial_sequence('reservation','reservation_id')) AS rid \gset

-- T1: check-out before check-in (must fail)
SAVEPOINT s1;
CALL check_out(:rid);
ROLLBACK TO SAVEPOINT s1;

-- T2: normal cycle (must succeed)
CALL check_in(:rid);
CALL check_out(:rid);

SELECT old_status, new_status FROM reservation_audit
WHERE reservation_id = :rid ORDER BY audit_id;

-- T3: check-out twice (must fail)
SAVEPOINT s2;
CALL check_out(:rid);
ROLLBACK TO SAVEPOINT s2;

ROLLBACK;
