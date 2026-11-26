-- Fixed reference data (the contract between M1 and M2)

-- 20 hotels: IDs 1..20 (synthetic data)
INSERT INTO hotel (hotel_id, name, address, stars)
SELECT i,
       'Hotel ' || c.city || ' ' || i,
       ROW(i || ' Main Street', c.city, c.city,
           lpad((i * 100)::text, 5, '0'))::address_t,
       3 + i % 3
FROM generate_series(1, 20) AS i
CROSS JOIN LATERAL (
    SELECT (ARRAY['Alger','Oran','Constantine','Annaba','Setif'])[1 + (i - 1) % 5] AS city
) AS c;

INSERT INTO room_type (type_id, name, capacity, base_price) VALUES
    (1, 'Single', 1,  6000),
    (2, 'Double', 2,  9000),
    (3, 'Twin',   2,  9500),
    (4, 'Family', 4, 14000),
    (5, 'Suite',  3, 22000);

-- 250 rooms per hotel: room_id = (hotel_id - 1) * 250 + n
INSERT INTO room (room_id, hotel_id, type_id, room_number, floor)
SELECT (h - 1) * 250 + n,
       h,
       1 + (n - 1) % 5,
       (1 + (n - 1) / 25) * 100 + 1 + (n - 1) % 25,
       1 + (n - 1) / 25
FROM generate_series(1, 20)  AS h
CROSS JOIN generate_series(1, 250) AS n;

-- Guests 1..20 (M2 adds 21..10000)
INSERT INTO guest (guest_id, first_name, last_name, email, phones)
SELECT i, 'Guest', 'Ref' || i, 'guest' || i || '@example.com',
       ARRAY['0550' || lpad(i::text, 6, '0')]
FROM generate_series(1, 20) AS i;

-- 2 staff per hotel: staff_id = 2h-1 (receptionist), 2h (manager)
INSERT INTO staff (staff_id, hotel_id, full_name, job, db_username)
SELECT (h - 1) * 2 + k,
       h,
       'Staff ' || h || '-' || k,
       CASE k WHEN 1 THEN 'receptionist' ELSE 'manager' END,
       'staff_h' || lpad(h::text, 2, '0') || CASE k WHEN 1 THEN '_a' ELSE '_b' END
FROM generate_series(1, 20) AS h
CROSS JOIN generate_series(1, 2) AS k;

INSERT INTO service (service_id, name, price) VALUES
    (1, 'Breakfast',        800),
    (2, 'Laundry',          500),
    (3, 'Airport transfer', 2500),
    (4, 'Spa',              3500),
    (5, 'Parking',          400);

-- Explicit IDs were used above: move the sequences forward
SELECT setval(pg_get_serial_sequence(t, c), m)
FROM (VALUES
    ('hotel',     'hotel_id',   20),
    ('room_type', 'type_id',    5),
    ('room',      'room_id',    5000),
    ('guest',     'guest_id',   20),
    ('staff',     'staff_id',   40),
    ('service',   'service_id', 5)
) AS v(t, c, m);
