-- Tests for the views. Changes are rolled back.

-- 1) The two counts must be equal
SELECT (SELECT count(*) FROM v_today_arrivals) AS view_rows,
       (SELECT count(*) FROM reservation
        WHERE check_in = current_date
          AND status IN ('confirmed', 'checked_in')) AS expected;

-- 2) The two totals must be equal
SELECT (SELECT sum(room_revenue) FROM mv_monthly_revenue) AS mv_total,
       (SELECT sum((check_out - check_in) * nightly_rate) FROM reservation
        WHERE status = 'checked_out') AS expected;

-- 3) A materialized view is stale until REFRESH
BEGIN;
INSERT INTO reservation (guest_id, room_id, created_by, check_in, check_out,
                         nightly_rate, status)
VALUES (1, 1, 1, '2040-01-01', '2040-01-04', 6000, 'checked_out');

SELECT count(*) AS before_refresh FROM mv_monthly_revenue   -- expected 0
WHERE hotel_id = 1 AND month = DATE '2040-01-01';

REFRESH MATERIALIZED VIEW mv_monthly_revenue;

SELECT stays, room_revenue FROM mv_monthly_revenue          -- expected 1, 18000
WHERE hotel_id = 1 AND month = DATE '2040-01-01';
ROLLBACK;
