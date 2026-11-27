CREATE INDEX idx_res_guest    ON reservation (guest_id, check_in);
CREATE INDEX idx_res_checkin  ON reservation (check_in, room_id);
CREATE INDEX idx_res_requests ON reservation USING gin (special_requests);
ANALYZE reservation;
