-- Security (M2): privileges and row-level security (RLS).
-- GRANT decides WHICH tables and actions a role may use.
-- RLS decides WHICH ROWS of reservation it may see or change.

-- 1) Read access. Payment tables and reservation_audit are not included.
GRANT SELECT ON hotel, room_type, room, guest, staff, service,
                reservation, service_usage, v_today_arrivals
    TO app_read, app_write;

-- 2) Writes of the application role
GRANT INSERT, UPDATE ON reservation TO app_write;
GRANT INSERT ON service_usage, card_payment, cash_payment TO app_write;
-- Needed by SELECT ... FOR UPDATE in book_room.
-- Trade-off: app_write can also change a room's status.
GRANT UPDATE (status) ON room TO app_write;

-- 3) admin (an application role, not a superuser)
GRANT SELECT, INSERT, UPDATE, DELETE ON
    hotel, room_type, room, guest, staff, service, reservation,
    service_usage, payment, card_payment, cash_payment, reservation_audit
    TO admin;
GRANT SELECT ON v_today_arrivals, mv_monthly_revenue TO admin;

-- The payment tables share the parent's sequence
GRANT USAGE ON SEQUENCE payment_payment_id_seq TO app_write, admin;

-- 4) Test users (lab only). Roles are shared by the whole cluster.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'staff_h01_a') THEN
        CREATE ROLE staff_h01_a LOGIN PASSWORD 'demo_only';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'staff_h02_a') THEN
        CREATE ROLE staff_h02_a LOGIN PASSWORD 'demo_only';
    END IF;
END $$;
GRANT app_write TO staff_h01_a, staff_h02_a;

-- 5) Row-level security: staff only see their own hotel's reservations.
-- Limit: payments and service_usage are NOT filtered by hotel.
ALTER TABLE reservation ENABLE ROW LEVEL SECURITY;

CREATE POLICY reservation_branch ON reservation
    FOR ALL TO app_read, app_write
    USING (EXISTS (
        SELECT 1 FROM room r JOIN staff s ON s.hotel_id = r.hotel_id
        WHERE r.room_id = reservation.room_id
          AND s.db_username = current_user))
    WITH CHECK (EXISTS (
        SELECT 1 FROM room r JOIN staff s ON s.hotel_id = r.hotel_id
        WHERE r.room_id = reservation.room_id
          AND s.db_username = current_user));

CREATE POLICY reservation_admin ON reservation
    FOR ALL TO admin USING (true) WITH CHECK (true);
