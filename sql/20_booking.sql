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


CREATE OR REPLACE PROCEDURE book_room(
    p_guest_id int,
    p_room_id  int,
    p_staff_id int,
    p_from     date,
    p_to       date,
    p_requests text[],
    OUT p_reservation_id bigint
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_hotel_id int;
    v_type_id  int;
    v_status   text;
    v_price    numeric(10,2);
BEGIN
    -- 1. Lock the room row until the transaction ends
    SELECT hotel_id, type_id, status
    INTO v_hotel_id, v_type_id, v_status
    FROM room
    WHERE room_id = p_room_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Room % does not exist', p_room_id;
    END IF;

    -- 2. The room must be active
    IF v_status <> 'active' THEN
        RAISE EXCEPTION 'Room % is not active', p_room_id;
    END IF;

    -- 3. The staff member must work in the same hotel
    IF NOT EXISTS (
        SELECT 1 FROM staff
        WHERE staff_id = p_staff_id
          AND hotel_id = v_hotel_id
    ) THEN
        RAISE EXCEPTION 'Staff % does not work in the hotel of room %',
            p_staff_id, p_room_id;
    END IF;

    -- 4. Check availability (after the lock)
    IF NOT is_room_available(p_room_id, p_from, p_to) THEN
        RAISE EXCEPTION 'Room % is not available from % to %',
            p_room_id, p_from, p_to;
    END IF;

    -- 5. Get the current price of this room type
    SELECT base_price INTO v_price
    FROM room_type
    WHERE type_id = v_type_id;

    -- 6. Create the reservation (NULL requests become an empty array)
    INSERT INTO reservation (guest_id, room_id, created_by, check_in,
                             check_out, nightly_rate, special_requests)
    VALUES (p_guest_id, p_room_id, p_staff_id, p_from,
            p_to, v_price, COALESCE(p_requests, '{}'))
    RETURNING reservation_id INTO p_reservation_id;
END;
$$;

REVOKE ALL ON PROCEDURE book_room(int, int, int, date, date, text[]) FROM PUBLIC;
GRANT EXECUTE ON PROCEDURE book_room(int, int, int, date, date, text[])
    TO app_write, admin;



CREATE OR REPLACE PROCEDURE check_in(p_reservation_id bigint)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status    text;
    v_check_in  date;
    v_check_out date;
BEGIN
    -- 1. Lock the reservation row
    SELECT status, check_in, check_out
    INTO v_status, v_check_in, v_check_out
    FROM reservation
    WHERE reservation_id = p_reservation_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Reservation % does not exist', p_reservation_id;
    END IF;

    -- 2. Only a confirmed reservation can be checked in
    IF v_status <> 'confirmed' THEN
        RAISE EXCEPTION 'Reservation % cannot be checked in (status: %)',
            p_reservation_id, v_status;
    END IF;

    -- 3. Today must be inside the stay
    IF current_date < v_check_in OR current_date >= v_check_out THEN
        RAISE EXCEPTION 'Check-in is not allowed today. Stay: % to %',
            v_check_in, v_check_out;
    END IF;

    -- 4. Change the status
    UPDATE reservation
    SET status = 'checked_in'
    WHERE reservation_id = p_reservation_id;
END;
$$;

REVOKE ALL ON PROCEDURE check_in(bigint) FROM PUBLIC;
GRANT EXECUTE ON PROCEDURE check_in(bigint) TO app_write, admin;



CREATE OR REPLACE PROCEDURE check_out(p_reservation_id bigint)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status text;
BEGIN
    -- 1. Lock the reservation row
    SELECT status
    INTO v_status
    FROM reservation
    WHERE reservation_id = p_reservation_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Reservation % does not exist', p_reservation_id;
    END IF;

    -- 2. Only a checked-in guest can check out
    IF v_status <> 'checked_in' THEN
        RAISE EXCEPTION 'Reservation % cannot be checked out (status: %)',
            p_reservation_id, v_status;
    END IF;

    -- 3. Change the status (the audit trigger logs it)
    -- Simplified rule: the dates do not change, so the guest
    -- pays for the whole booked stay.
    UPDATE reservation
    SET status = 'checked_out'
    WHERE reservation_id = p_reservation_id;
END;
$$;

REVOKE ALL ON PROCEDURE check_out(bigint) FROM PUBLIC;
GRANT EXECUTE ON PROCEDURE check_out(bigint) TO app_write, admin;



CREATE OR REPLACE PROCEDURE cancel_reservation(p_reservation_id bigint)
LANGUAGE plpgsql
AS $$
DECLARE
    v_status text;
BEGIN
    -- 1. Lock the reservation row
    SELECT status
    INTO v_status
    FROM reservation
    WHERE reservation_id = p_reservation_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Reservation % does not exist', p_reservation_id;
    END IF;

    -- 2. Only a confirmed reservation can be cancelled
    IF v_status <> 'confirmed' THEN
        RAISE EXCEPTION 'Reservation % cannot be cancelled (status: %)',
            p_reservation_id, v_status;
    END IF;

    -- 3. Change the status (the audit trigger logs it)
    UPDATE reservation
    SET status = 'cancelled'
    WHERE reservation_id = p_reservation_id;
END;
$$;

REVOKE ALL ON PROCEDURE cancel_reservation(bigint) FROM PUBLIC;
GRANT EXECUTE ON PROCEDURE cancel_reservation(bigint) TO app_write, admin;

-- Available rooms of one hotel for a period
CREATE OR REPLACE FUNCTION search_available_rooms(
    p_hotel_id int,
    p_from     date,
    p_to       date
)
RETURNS TABLE (
    room_id     int,
    room_number int,
    room_type   text,
    capacity    int,
    price       numeric
)
LANGUAGE sql
AS $$
    SELECT r.room_id, r.room_number, t.name, t.capacity, t.base_price
    FROM room r
    JOIN room_type t ON t.type_id = r.type_id
    WHERE r.hotel_id = p_hotel_id
      AND is_room_available(r.room_id, p_from, p_to)
    ORDER BY r.room_number;
$$;

REVOKE ALL ON FUNCTION search_available_rooms(int, date, date) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION search_available_rooms(int, date, date)
    TO app_write, admin;
