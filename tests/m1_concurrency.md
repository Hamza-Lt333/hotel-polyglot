# M1: Concurrent Booking Test

Environment: course lab, PostgreSQL 18.6, database `hotel_db`, two psql sessions.

## Goal
Show that two overlapping bookings of the same room, made at the same time,
cannot both succeed.

## Anomaly
Without protection, two transactions can both check that no overlapping
reservation exists, and then both insert one (phantom / write skew).
The result would be a double booking.

## Protection
1. `book_room` locks the **room** row with `SELECT ... FOR UPDATE` before it
   checks availability. The room row is locked because the new reservation
   row does not exist yet.
2. The isolation level is `READ COMMITTED`: after B gets the lock, its next
   statement takes a new snapshot, so it sees A's committed reservation.
3. Safety net: the `reservation_no_overlap` exclusion constraint rejects
   overlapping non-cancelled stays, even without the procedure.
   (This test shows the lock and the availability check; it does not
   trigger the constraint.)

## Steps
Start from a clean database: `bash scripts/run_sql.sh --reset`

| Step | Session | Command | Observed result |
|---|---|---|---|
| 1 | A | `BEGIN ISOLATION LEVEL READ COMMITTED;` then `CALL book_room(1, 10, 1, '2030-03-01', '2030-03-05', NULL, NULL);` | Succeeds, reservation id 1, not committed |
| 2 | B | `BEGIN ISOLATION LEVEL READ COMMITTED;` then `CALL book_room(2, 10, 1, '2030-03-03', '2030-03-07', NULL, NULL);` | **Waits** |
| 3 | A | `COMMIT;` | B resumes and fails: `Room 10 is not available from 2030-03-03 to 2030-03-07` |
| 4 | B | `ROLLBACK;` | B's transaction ends |
| 5 | A | Verification query below | **One row only** (guest 1) |

```sql
SELECT reservation_id, guest_id, room_id, check_in, check_out, status
FROM reservation
WHERE room_id = 10;
```

## Screenshots

### B waits for the lock
![B waits](screenshots/01_b_waits.png)

### A commits, B is rejected
![B fails](screenshots/02_b_fails.png)

### No double booking
![One reservation](screenshots/03_one_row.png)

## Conclusion
The second booking waited for the first one to finish and was then rejected.
Only one reservation was stored.

## Other tests
Each test ran inside `BEGIN ... ROLLBACK`.

| # | Test | Observed result |
|---|---|---|
| T1 | Back-to-back bookings, same room | Both succeed |
| T2 | Check-out before check-in | Rejected: `Check-out ... must be after check-in ...` |
| T3 | Room does not exist | Rejected: `Room 99999 does not exist` |
| T4 | Staff member from another hotel | Rejected: `Staff 3 does not work in the hotel of room 1` |
| T5 | Room in maintenance | Rejected: `Room 1 is not active` |

After the tests, room 1 was `active` with 0 reservations.
