-- Volume data (M2). Runs after 01_schema.sql and 02_reference.sql.
-- All data is synthetic and ends before 2028.
BEGIN;

-- 1) Guests 21..10000
INSERT INTO guest (guest_id, first_name, last_name, email)
SELECT i, 'Guest', 'Gen' || i, 'guest' || i || '@example.com'
FROM generate_series(21, 10000) AS i;
SELECT setval(pg_get_serial_sequence('guest', 'guest_id'), 10000);

-- 2) 200 stays per room = 1,000,000 rows. One stay per 10-day slot: no overlap.
-- Offset (0..5) + length (1..4) never exceeds the slot.
INSERT INTO reservation (guest_id, room_id, created_by, check_in, check_out,
                         nightly_rate, status, special_requests)
SELECT 1 + (r.room_id * 31 + s.n * 17) % 10000,
       r.room_id,
       2 * r.hotel_id - 1,                  -- the hotel's receptionist
       d.d_in,
       d.d_out,
       t.base_price,
       CASE
           WHEN (r.room_id + s.n) % 20 = 0 THEN 'cancelled'
           WHEN d.d_out <= current_date    THEN 'checked_out'
           WHEN d.d_in  <= current_date    THEN 'checked_in'
           ELSE 'confirmed'
       END,
       CASE
           WHEN (r.room_id + s.n * 7) % 200 = 0 THEN ARRAY['wheelchair']
           WHEN (r.room_id + s.n) % 10 = 0      THEN ARRAY['late_checkin']
           ELSE '{}'::text[]
       END
FROM room r
JOIN room_type t USING (type_id)
CROSS JOIN generate_series(0, 200 - 1) AS s(n)
CROSS JOIN LATERAL (
    SELECT DATE '2022-01-01' + s.n * 10 + r.room_id % 6 AS d_in,
           DATE '2022-01-01' + s.n * 10 + r.room_id % 6
               + 1 + (r.room_id + s.n) % 4 AS d_out
) AS d;

-- 3) Service usage: 1 in 4 of the stays that have started.
-- unit_price copies the current price, so later price changes keep history.
INSERT INTO service_usage (reservation_id, service_id, quantity,
                           unit_price, used_at)
SELECT res.reservation_id,
       sv.service_id,
       1 + res.reservation_id % 3,
       sv.price,
       res.check_in + TIME '09:00'
FROM reservation res
JOIN service sv ON sv.service_id = 1 + res.reservation_id % 5
WHERE res.status IN ('checked_in', 'checked_out')
  AND res.reservation_id % 4 = 0;

-- 4) Payments (synthetic rule): a paid stay is a checked_out stay, paid once,
-- in full (room charge + services).
-- reservation_id % 5 = 0 -> card, % 5 = 1 -> cash, others stay unpaid.
-- Services are summed once per reservation in a subquery, so the join
-- cannot repeat the room charge (and it is fast without an index).
INSERT INTO card_payment (reservation_id, amount, paid_at,
                          card_last4, transaction_ref)
SELECT res.reservation_id,
       (res.check_out - res.check_in) * res.nightly_rate
           + COALESCE(x.services, 0),
       res.check_out + TIME '11:00',
       lpad((res.reservation_id % 10000)::text, 4, '0'),
       'TX-' || res.reservation_id
FROM reservation res
LEFT JOIN (SELECT reservation_id, sum(quantity * unit_price) AS services
           FROM service_usage
           GROUP BY reservation_id) AS x USING (reservation_id)
WHERE res.status = 'checked_out'
  AND res.reservation_id % 5 = 0;

INSERT INTO cash_payment (reservation_id, amount, paid_at, received_by)
SELECT res.reservation_id,
       (res.check_out - res.check_in) * res.nightly_rate
           + COALESCE(x.services, 0),
       res.check_out + TIME '11:00',
       res.created_by
FROM reservation res
LEFT JOIN (SELECT reservation_id, sum(quantity * unit_price) AS services
           FROM service_usage
           GROUP BY reservation_id) AS x USING (reservation_id)
WHERE res.status = 'checked_out'
  AND res.reservation_id % 5 = 1;

COMMIT;

-- Refresh planner statistics after the bulk load
ANALYZE;
