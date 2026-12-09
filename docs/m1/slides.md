# Slides: M1 part

## Slide 1: Booking life cycle
- `search_available_rooms` → `book_room` → `check_in` → `check_out`
- Alternative: `cancel_reservation`
- Say: each step is checked in the database.

## Slide 2: The problem: double booking
- Two receptionists check the same room at the same time
- Both see it free, both insert
- Phantom / write skew
- Say: we cannot lock a reservation that does not exist yet.

## Slide 3: Our solution
- Lock the room row (`FOR UPDATE`), then check, then insert
- `READ COMMITTED`: the check after the lock sees the committed booking
- Safety net: exclusion constraint
- Visual: `tests/screenshots/01_b_waits.png` and `02_b_fails.png`

## Slide 4: Audit and security
- Trigger logs creation and real status changes
- `SECURITY DEFINER` with a fixed `search_path`
- Staff user: own hotel works, other hotel is rejected, audit table is not readable
- Say: staff cannot read the audit table, yet their actions are logged.

## Slide 5: Reviews in MongoDB
- Nested ratings, tags array, optional reply
- 20,000 synthetic documents
- Alternative: JSONB. Trade-off: no foreign keys, second system

## Slide 6: MongoDB queries
- Latest reviews, poor cleanliness without reply (5,597)
- Aggregations: averages per hotel, tag frequencies
- Visual: `docs/m1/screenshots/mongo_q3.png`

## Slide 7: Performance of the booking routines
- Availability check: `Index Scan using reservation_no_overlap`, 0.67 ms on 1,000,000 reservations
- `search_available_rooms`: 250 calls of `is_room_available`, 6.9 ms
- Audit trigger: about 15 microseconds per row, whole update about 37% slower
- Say: the index comes with the constraint that prevents double booking; the trigger cost is the price of the audit log.
- Visual: the plan lines from `performance/m1_run1.txt`

## Live demo (M1)
1. Two-session concurrent booking
2. `tests/m1_check_out.sql`
3. `tests/m1_cancel_search.sql`
4. `tests/m1_security_integration.sql`
5. `mongo/reviews/queries.js`
6. (Optional) `performance/m1_booking_performance.sql`: show the `Index Scan` and the `Trigger` line
