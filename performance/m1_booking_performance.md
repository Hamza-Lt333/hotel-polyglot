# M1 Booking Performance Study

Scope: PostgreSQL performance of the booking routines and the audit trigger (written by M1).
Data: 1,000,000 reservations, 5,000 rooms, 20 hotels. Script: `performance/m1_booking_performance.sql`.
Method: `EXPLAIN (ANALYZE, BUFFERS)`, 3 batches x 3 runs = 9 runs, median reported. Raw output: `performance/m1_run*.txt`.

## Results (median of 9 runs)

| Study | What is measured | Time |
|---|---|---|
| 1  | Availability check, one room, free period (2030) | 0.67 ms |
| 1b | Availability check, one room, busy period (2024) | 0.11 ms |
| 2  | `search_available_rooms` for one hotel (250 rooms) | 6.87 ms |
| 3a | UPDATE status of 10,000 reservations, with audit trigger | 585 ms |
| 3b | Same UPDATE, trigger disabled | 426 ms |

## Study 1 - Availability check uses the exclusion-constraint index

The overlap check (`daterange(check_in, check_out) && ...` for one room) is answered by
`Index Scan using reservation_no_overlap`, not by reading the whole 1,000,000-row table.
This GiST index is created automatically by the `EXCLUDE USING gist` constraint, so it is
not an index added by the performance study: the same constraint that prevents double
booking also makes `is_room_available` fast. Both queries finish in under 1 ms.

## Study 2 - search_available_rooms

The function calls `is_room_available` once per room of the hotel (250 calls).
It takes about 6.9 ms, about 0.027 ms per room, which is consistent with Study 1.
Cost grows linearly with the number of rooms of the hotel.

## Study 3 - Cost of the audit trigger

For 10,000 status updates, `EXPLAIN ANALYZE` reports
`Trigger trg_reservation_audit: calls=10000`, median time 146 ms (about 14.6 microseconds per row).
Total time is 585 ms with the trigger and 426 ms without it (about 37% more).
In both runs the UPDATE plan is the same: a `Seq Scan` on `reservation` (about 93 ms) plus an
`Index Scan using reservation_pkey` to pick the 10,000 ids (about 170 ms). So the difference
between 3a and 3b (about 159 ms) is the trigger work and the audit inserts, which matches
the 146 ms reported on the trigger line.
All tests ran inside `BEGIN ... ROLLBACK`, and the trigger was re-enabled afterwards
(checked with `pg_trigger.tgenabled`), so no data was changed.

## Trade-off

The trigger adds a small cost to each status change (about 15 microseconds per row) and
writes one extra row per change into `reservation_audit`. In return, every insert and
status change is logged automatically, even if someone updates the table directly.
For a hotel system, where status changes are far less frequent than reads, this cost is acceptable.
It would matter only for very large bulk updates.

## Limits

- Measured on a laptop in a Docker container; absolute times will differ on other machines.
- Study 3 compares two separate executions, so the cached data differs slightly; the trigger line is the most reliable number.
- No new index was added in this study; Study 1 uses the index that the exclusion constraint already creates.
