-- Billing (M2)
-- Bill = nights * nightly_rate + sum(quantity * unit_price) of the services.
-- Simplified business rule: a cancelled reservation costs 0.
-- SECURITY INVOKER (default): the caller's privileges and RLS apply.
CREATE OR REPLACE FUNCTION calculate_bill(p_reservation_id bigint)
RETURNS numeric
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_room     numeric;
    v_status   text;
    v_services numeric;
BEGIN
    SELECT (check_out - check_in) * nightly_rate, status
    INTO v_room, v_status
    FROM reservation
    WHERE reservation_id = p_reservation_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Reservation % does not exist', p_reservation_id;
    END IF;

    IF v_status = 'cancelled' THEN
        RETURN 0;
    END IF;

    -- Separate query: joining services would repeat the room charge.
    SELECT COALESCE(sum(quantity * unit_price), 0)
    INTO v_services
    FROM service_usage
    WHERE reservation_id = p_reservation_id;

    RETURN v_room + v_services;
END;
$$;

REVOKE ALL ON FUNCTION calculate_bill(bigint) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION calculate_bill(bigint) TO app_read, app_write, admin;
