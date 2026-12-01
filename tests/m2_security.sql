-- Security tests (M2). Run as a file, WITHOUT ON_ERROR_STOP:
-- the errors marked "must fail" are intentional. Changes are rolled back.
\set ECHO queries

-- Reference values, as student (superuser: bypasses RLS)
SELECT count(*) FILTER (WHERE room_id <= 250)             AS hotel_1,
       count(*) FILTER (WHERE room_id BETWEEN 251 AND 500) AS hotel_2,
       count(*)                                           AS all_hotels
FROM reservation;
SELECT reservation_id AS h2_res FROM reservation
WHERE room_id = 251 LIMIT 1 \gset

-- A) staff_h01_a sees hotel 1 only
SET ROLE staff_h01_a;
SELECT count(*) AS visible FROM reservation;                    -- = hotel_1
SELECT count(*) AS other FROM reservation WHERE room_id > 250;  -- 0
SELECT DISTINCT hotel_id FROM v_today_arrivals;                 -- 1 or no row
SELECT count(*) FROM reservation_audit;               -- must fail: permission
SELECT count(*) FROM payment;                         -- must fail: permission
SELECT count(*) FROM mv_monthly_revenue;              -- must fail: permission
SELECT calculate_bill(:h2_res);                       -- must fail: not found

BEGIN;
UPDATE reservation SET status = 'cancelled'
WHERE reservation_id = :h2_res;                       -- UPDATE 0
INSERT INTO reservation (guest_id, room_id, created_by, check_in, check_out,
                         nightly_rate)
VALUES (1, 251, 3, '2041-01-01', '2041-01-02', 6000); -- must fail: RLS
ROLLBACK;

BEGIN;
INSERT INTO reservation (guest_id, room_id, created_by, check_in, check_out,
                         nightly_rate)
VALUES (1, 1, 1, '2041-01-01', '2041-01-02', 6000);   -- own hotel: INSERT 0 1
ROLLBACK;
RESET ROLE;

-- B) staff_h02_a sees hotel 2 only
SET ROLE staff_h02_a;
SELECT count(*) AS visible FROM reservation;                    -- = hotel_2
SELECT count(*) AS other FROM reservation
WHERE room_id NOT BETWEEN 251 AND 500;                          -- 0
RESET ROLE;

-- C) app_read is not listed in staff: no rows, and no writes
SET ROLE app_read;
SELECT count(*) AS visible FROM reservation;                    -- 0
UPDATE reservation SET status = 'cancelled';          -- must fail: permission
RESET ROLE;

-- D) admin sees every hotel
SET ROLE admin;
SELECT count(*) AS visible FROM reservation;                    -- = all_hotels
SELECT count(*) > 0 AS has_revenue FROM mv_monthly_revenue;     -- t
RESET ROLE;

-- E) Booking life cycle with a staff user
BEGIN;
-- as student: a reservation in hotel 2
CALL book_room(1, 251, 3, '2040-01-01', '2040-01-02', NULL, NULL) \gset other_

SET ROLE staff_h01_a;

-- another hotel: both must fail ("does not exist", RLS hides the row)
SAVEPOINT s1;
CALL check_in(:other_p_reservation_id);
ROLLBACK TO SAVEPOINT s1;
CALL check_out(:other_p_reservation_id);
ROLLBACK TO SAVEPOINT s1;

-- own hotel: the whole cycle must succeed
SELECT room_id AS room FROM room
WHERE hotel_id = 1
  AND is_room_available(room_id, current_date, current_date + 1)
ORDER BY room_id LIMIT 1 \gset
CALL book_room(1, :room, 1, current_date, current_date + 1, NULL, NULL) \gset own_
CALL check_in(:own_p_reservation_id);
CALL check_out(:own_p_reservation_id);
SELECT status FROM reservation
WHERE reservation_id = :own_p_reservation_id;   -- checked_out

ROLLBACK;

-- F) Cancellation and room search with a staff user
BEGIN;
-- as student: a reservation in hotel 2
CALL book_room(1, 251, 3, '2040-03-01', '2040-03-02', NULL, NULL) \gset other_

SET ROLE staff_h01_a;

-- own hotel: search, book, cancel
SELECT room_id AS room
FROM search_available_rooms(1, '2040-03-01', '2040-03-02') LIMIT 1 \gset
CALL book_room(1, :room, 1, '2040-03-01', '2040-03-02', NULL, NULL) \gset own_
CALL cancel_reservation(:own_p_reservation_id);
SELECT status FROM reservation
WHERE reservation_id = :own_p_reservation_id;   -- cancelled

-- another hotel: must fail ("does not exist")
CALL cancel_reservation(:other_p_reservation_id);

ROLLBACK;
