# Report: Booking Operations and MongoDB Reviews (M1)

Environment: course Docker lab, PostgreSQL 18.6 (`hotel_db`) and MongoDB 8 (`hotel`).
Schema diagram: [`../er_diagram.png`](../er_diagram.png). In it, `card_payment` and
`cash_payment` inherit from `payment` (not drawn), and `reservation_audit` has no
foreign key on purpose, so the history is kept.

## 1. PL/pgSQL and SQL routines

| Routine | Type | Role |
|---|---|---|
| `is_room_available(room, from, to)` | function | The room is active and has no overlapping non-cancelled stay |
| `search_available_rooms(hotel, from, to)` | SQL function returning a table | Available rooms with type, capacity and current price; reuses `is_room_available` |
| `book_room(...)` | procedure | Safe booking (critical operation) |
| `check_in(id)` | procedure | `confirmed` to `checked_in`, only during the stay dates |
| `check_out(id)` | procedure | `checked_in` to `checked_out` |
| `cancel_reservation(id)` | procedure | `confirmed` to `cancelled`; the period becomes available again |
| `log_reservation_status()` | trigger function | Audit of new reservations and status changes |

Life cycle through the procedures:

    confirmed --check_in--> checked_in --check_out--> checked_out
        |
        +--cancel_reservation--> cancelled

`check_in`, `check_out` and `cancel_reservation` lock the reservation row with
`SELECT ... FOR UPDATE` before checking its status, so two sessions cannot change
the same reservation on the basis of the same old status.

Design choices:
- `book_room` stores the current `base_price` in `nightly_rate`, so a later price
  change does not modify existing reservations.
- `book_room` checks that the staff member works in the hotel of the room.
- Simplified business rule: `check_out` does not change the dates, so a guest who
  leaves early pays for the whole booked stay.
- Execute privileges are revoked from `PUBLIC` and granted to specific roles. The
  booking procedures and the room search are `SECURITY INVOKER`, so the caller's
  privileges and row-level security apply.

## 2. Transaction safety

**Anomaly:** two transactions both check that a room is free, then both insert an
overlapping reservation (phantom / write skew), which is a double booking.

**Solution in `book_room`:** lock first, then check, then insert.
1. `SELECT ... FROM room WHERE room_id = ... FOR UPDATE`. The room row is locked
   because it already exists, while the new reservation row does not.
2. A second booking of the same room waits until the first transaction ends.
3. Under `READ COMMITTED`, the availability check that runs after the lock takes a
   new snapshot, so it sees the committed reservation and rejects the request.
   The operation must run at this isolation level; at higher levels the snapshot
   may be older than the other commit.

**Safety net:** the exclusion constraint `reservation_no_overlap` rejects
overlapping non-cancelled stays in the same room, also for inserts that do not use
the procedure. Stays are `[check_in, check_out)`, so a guest can arrive on the day
another one leaves.

**Test** (two psql sessions, details in `tests/m1_concurrency.md`): session B waited
while A's transaction was open. After A's `COMMIT`, B was rejected with
`Room 10 is not available`, and only one reservation was stored. This test shows the
lock and the availability check; it does not trigger the exclusion constraint.

![B waits](../../tests/screenshots/01_b_waits.png)
![B is rejected](../../tests/screenshots/02_b_fails.png)
![One reservation](../../tests/screenshots/03_one_row.png)

## 3. Audit trigger

`AFTER INSERT OR UPDATE OF status ON reservation FOR EACH ROW`.
- A new reservation is logged with `old_status = NULL`.
- An update is logged only if `OLD.status IS DISTINCT FROM NEW.status`.
- The function is `SECURITY DEFINER`, so it can write the audit row although the
  staff user has no direct access to the audit table. A fixed `search_path`
  reduces the risk of this elevated function using a wrong object.
- `changed_by` defaults to `session_user`, the user who opened the connection.
  With `SET ROLE` in tests, it keeps the original login name.
- Audit rows are part of the same transaction: a `ROLLBACK` removes them too.
- The volume data is loaded before the trigger is created, so the audit table is
  empty after a build.

## 4. Tests and results

| Test | Result |
|---|---|
| Back-to-back bookings of one room | Both succeed |
| Reversed dates, unknown room, staff of another hotel, room in maintenance | All rejected |
| Check-out before check-in, check-out twice | Rejected |
| `confirmed`, `checked_in`, `checked_out` cycle | Succeeds, three audit rows |
| Available rooms of hotel 1 for a 2030 period | 250, then 249 after a booking, then 250 after cancelling it |
| Cancelling twice, cancelling an unknown reservation | Rejected |

**Integration with M2's privileges and row-level security**
(`tests/m1_security_integration.sql`, saved output in `m1_security_output.txt`),
run as `staff_h01_a` on 1,000,000 reservations:

| Check | Result |
|---|---|
| Visible reservations | 50,000, none from another hotel |
| Booking, check-in and check-out in the own hotel | Succeed |
| Booking in another hotel | Rejected by row-level security |
| Check-in and check-out in another hotel | Rejected: the row is hidden, so it "does not exist" |
| Direct read of the audit table | Permission denied |
| Trigger | Logged the three steps of the staff user |

This integration test covers `book_room`, `check_in` and `check_out`. It does not
cover `cancel_reservation` or `search_available_rooms`.

## 5. MongoDB: guest reviews

### Document model (collection `reviews`)

```js
{
  hotel_id: 18, guest_id: 1816, type_id: 3,
  created_at: ISODate("2025-02-11"),
  ratings: { overall: 3, cleanliness: 3, service: 1 },   // nested document
  comment: "Average stay",
  tags: ["family", "central"],                            // array
  reply: { text: "Thank you for your feedback",           // optional
           replied_at: ISODate("2025-02-17") }
}
```

20,000 synthetic documents are generated with a fixed seed (reproducible) and
inserted in batches of 1,000. By design about 30% have a reply. The IDs follow the
same ranges as PostgreSQL.

### Justification
**Access pattern:** a review is written and read as one unit. A review page needs the
ratings, comment, tags and the hotel's reply together, mostly filtered by hotel.

**Why a document store:** nested ratings, a list of tags and an optional reply fit
naturally in one document, so reading a review needs no joins. A document without a
reply simply has no `reply` field. The aggregation pipeline gives per-hotel
averages (`$group`) and tag frequencies (`$unwind`, `$group`).

**What PostgreSQL would cost:** a normalized design needs extra tables (for example
reviews, tags and replies) and joins to rebuild one review. PostgreSQL could also
store this in a `JSONB` column with a GIN index, which is a valid alternative.
MongoDB is chosen because the whole slice is document-shaped, but this dataset does
not prove that MongoDB is faster.

**What we lose:** no foreign keys to `guest` or `hotel`, no single transaction with
the PostgreSQL data, and a second system to run. We did not define a schema
validator, so the application must keep the documents consistent.

### Queries (`mongo/reviews/queries.js`)

| # | Query | Operators | Result |
|---|---|---|---|
| Q1 | Last 10 reviews of hotel 1 | `find`, `sort`, `limit` | 10 documents, newest first |
| Q2 | Poor cleanliness (2 or less) with no reply | `$lte`, `$exists` | 5,597 reviews |
| Q3 | Review count and average ratings per hotel | `$group`, `$avg`, `$project` | 20 hotels, 20,000 reviews in total; average overall from 2.96 to 3.10 |
| Q4 | Most frequent tags | `$unwind`, `$group` | 6 tags, 19,978 uses; `central` first (3,428) |

The hotel averages are close because the ratings are random. They say nothing about
real hotel quality, and the reviews do not prove that a guest stayed.

![Q1](screenshots/mongo_q1.png)
![Q2](screenshots/mongo_q2.png)
![Q3](screenshots/mongo_q3.png)
![Q4](screenshots/mongo_q4.png)

## 6. Performance of the booking routines

Measured with `EXPLAIN (ANALYZE, BUFFERS)` on 1,000,000 reservations, median of 9 runs
(script `performance/m1_booking_performance.sql`, analysis `performance/m1_booking_performance.md`).

| Study | What is measured | Time |
|---|---|---|
| 1  | Availability check for one room, free period | 0.67 ms |
| 1b | Availability check for one room, busy period | 0.11 ms |
| 2  | `search_available_rooms` for a hotel of 250 rooms | 6.87 ms |
| 3a | 10,000 status updates with the audit trigger | 585 ms |
| 3b | The same updates without the trigger | 426 ms |

- **Availability check:** the plan is `Index Scan using reservation_no_overlap`, not a scan
  of the whole table. This GiST index comes with the exclusion constraint, so the rule that
  prevents double booking also makes the check fast. We did not add it for the study.
- **Room search:** the function calls `is_room_available` once per room (250 calls), about
  0.027 ms each, so the cost grows with the number of rooms of the hotel.
- **Audit trigger:** `EXPLAIN` reports the trigger alone at about 146 ms for 10,000 calls
  (about 15 microseconds per row), and the whole update is about 37% slower. The plan of the
  update itself is the same in both runs, so the difference comes from the trigger and the
  audit inserts. This is the price of logging every status change, which is acceptable
  because status changes are rare compared with reads.
- **Limits:** laptop in a Docker container; 3a and 3b are separate executions, so the cached
  data differs slightly and the trigger line is the most reliable number.

## 7. Limitations and what we would change
- `book_room` checks the hotel of `created_by`, but not that it is the logged-in
  staff member, so one could record a booking under a colleague of the same hotel.
- Staff can insert and update reservations (the procedures run with their
  privileges). Direct SQL can therefore skip the checks of the procedures, such as
  the allowed status changes. Constraints, row-level security and the audit trigger
  still apply.
- `book_room` accepts a check-in date in the past.
- `search_available_rooms` is only reliable for the staff member's own hotel:
  row-level security hides other hotels' reservations. It does not reserve a room;
  `book_room` checks again after the lock.
- We did not add or measure MongoDB indexes for the review queries.
