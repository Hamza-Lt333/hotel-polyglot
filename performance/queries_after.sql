-- Q1: a guest's booking history
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM reservation WHERE guest_id = 42 ORDER BY check_in DESC;

-- Q2: arrivals at a hotel on a date
EXPLAIN (ANALYZE, BUFFERS)
SELECT res.*, r.room_number
FROM reservation res
JOIN room r USING (room_id)
WHERE r.hotel_id = 1 AND res.check_in = DATE '2026-09-07';

-- Q3: reservations with a wheelchair request
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM reservation WHERE special_requests @> ARRAY['wheelchair'];
