CREATE OR REPLACE FUNCTION log_reservation_status()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    IF TG_OP = 'INSERT' THEN
        -- New reservation: there is no old status
        INSERT INTO reservation_audit (reservation_id, old_status, new_status)
        VALUES (NEW.reservation_id, NULL, NEW.status);

    ELSIF OLD.status IS DISTINCT FROM NEW.status THEN
        -- Log the update only if the status really changed
        INSERT INTO reservation_audit (reservation_id, old_status, new_status)
        VALUES (NEW.reservation_id, OLD.status, NEW.status);
    END IF;

    RETURN NULL;   -- the return value is ignored in an AFTER trigger
END;
$$;

DROP TRIGGER IF EXISTS trg_reservation_audit ON reservation;

CREATE TRIGGER trg_reservation_audit
AFTER INSERT OR UPDATE OF status ON reservation
FOR EACH ROW
EXECUTE FUNCTION log_reservation_status();
