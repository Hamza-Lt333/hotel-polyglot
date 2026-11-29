-- Views (M2)

-- Today's arrivals. security_invoker: the view uses the CALLER's privileges,
-- so row-level security applies to the person reading it.
CREATE VIEW v_today_arrivals WITH (security_invoker = true) AS
SELECT res.reservation_id,
       h.hotel_id,
       h.name AS hotel_name,
       r.room_number,
       g.guest_id,
       g.first_name,
       g.last_name,
       res.check_in,
       res.check_out,
       res.status,
       res.special_requests
FROM reservation res
JOIN guest g USING (guest_id)
JOIN room  r USING (room_id)
JOIN hotel h USING (hotel_id)
WHERE res.check_in = current_date
  AND res.status IN ('confirmed', 'checked_in');

-- Monthly ROOM revenue per hotel: room charge of checked_out reservations,
-- assigned to the check-out month. Services are not included, and this is
-- not the money actually collected (see the payment tables).
-- Stored result: it changes only after REFRESH.
CREATE MATERIALIZED VIEW mv_monthly_revenue AS
SELECT h.hotel_id,
       h.name AS hotel_name,
       date_trunc('month', res.check_out)::date AS month,
       count(*) AS stays,
       sum((res.check_out - res.check_in) * res.nightly_rate) AS room_revenue
FROM reservation res
JOIN room  r USING (room_id)
JOIN hotel h USING (hotel_id)
WHERE res.status = 'checked_out'
GROUP BY h.hotel_id, h.name, date_trunc('month', res.check_out);

-- One row per hotel and month (also required by REFRESH ... CONCURRENTLY)
CREATE UNIQUE INDEX ON mv_monthly_revenue (hotel_id, month);
