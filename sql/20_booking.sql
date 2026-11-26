CREATE OR REPLACE FUNCTION is_room_available(
    p_room_id int,
    p_from    date,
    p_to      date
) RETURNS boolean
LANGUAGE plpgsql
AS $$
BEGIN
    -- 1. No parameter may be NULL
    IF p_room_id IS NULL OR p_from IS NULL OR p_to IS NULL THEN
        RAISE EXCEPTION 'Room id and dates must not be NULL';
    END IF;

    -- 2. Check-out must be after check-in
    IF p_to <= p_from THEN
        RAISE EXCEPTION 'Check-out (%) must be after check-in (%)', p_to, p_from;
    END IF;

    -- 3. The room must exist and be active
    IF NOT EXISTS (
        SELECT 1 FROM room
        WHERE room_id = p_room_id
          AND status = 'active'
    ) THEN
        RETURN false;
    END IF;

    -- 4. No non-cancelled reservation may overlap the period
    IF EXISTS (
        SELECT 1 FROM reservation
        WHERE room_id = p_room_id
          AND status <> 'cancelled'
          AND daterange(check_in, check_out) && daterange(p_from, p_to)
    ) THEN
        RETURN false;
    END IF;

    -- 5. All checks passed
    RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION is_room_available(int, date, date) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION is_room_available(int, date, date)
    TO app_read, app_write, admin;
