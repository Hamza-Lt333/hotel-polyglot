-- Tests for calculate_bill. Everything is rolled back.
-- The last test raises an error on purpose.
BEGIN;

-- 3 nights * 6000 = 18000
INSERT INTO reservation (guest_id, room_id, created_by, check_in, check_out,
                         nightly_rate)
VALUES (1, 1, 1, '2040-01-01', '2040-01-04', 6000)
RETURNING reservation_id AS rid \gset

SELECT calculate_bill(:rid) AS no_services, 18000 AS expected;

-- + 2 * 800 + 1 * 500 = 20100
INSERT INTO service_usage (reservation_id, service_id, quantity, unit_price)
VALUES (:rid, 1, 2, 800),
       (:rid, 2, 1, 500);

SELECT calculate_bill(:rid) AS with_services, 20100 AS expected;

UPDATE reservation SET status = 'cancelled' WHERE reservation_id = :rid;

SELECT calculate_bill(:rid) AS cancelled, 0 AS expected;

-- Expected: ERROR  Reservation -1 does not exist
SELECT calculate_bill(-1);

ROLLBACK;
