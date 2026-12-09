# Performance study (M2)

## Setup
- Table `reservation`: 1,000,000 synthetic rows (`sql/10_seed_volume.sql`), check-outs up to 2027-06-22.
- Measured on 2026-11-27 with `EXPLAIN (ANALYZE, BUFFERS)`, Docker lab, one machine.
- Each query file was run 3 times; the median execution time is reported.
- "Before" means without our three indexes. The primary key and the GiST index of the
  overlap constraint already existed.

## Queries
| # | Query |
|---|---|
| Q1 | Booking history of guest 42, newest first |
| Q2 | Arrivals at hotel 1 on 2026-09-07 (join with `room`) |
| Q3 | Reservations with `special_requests @> ARRAY['wheelchair']` |

## Results (default settings)
| Query | Plan before | Time before | Plan after | Time after | Speed-up |
|---|---|---|---|---|---|
| Q1 | Parallel Seq Scan | 67.76 ms | Bitmap Index Scan (`idx_res_guest`) + Bitmap Heap Scan | 1.07 ms | about 63x |
| Q2 | Parallel Seq Scan | 68.55 ms | Index Scan (`idx_res_checkin`) | 0.93 ms | about 74x |
| Q3 | Parallel Seq Scan | 158.30 ms | Bitmap Index Scan (`idx_res_requests`, GIN) + Bitmap Heap Scan | 20.93 ms | about 7.6x |

## Second measurement: parallelism disabled
`max_parallel_workers_per_gather = 0`, same setting before and after. This is **not** the
default behaviour. It shows the cost of a scan done by a single process.

| Query | Time before (Seq Scan) | Time after | Speed-up |
|---|---|---|---|
| Q1 | 109.03 ms | 1.10 ms | about 99x |
| Q2 | 96.73 ms | 1.29 ms | about 75x |
| Q3 | 299.64 ms | 29.34 ms | about 10x |

## Analysis
- With default settings, only Q3 exceeded 100 ms before indexing. Q1 and Q2 took about
  68 ms because the scan was shared between 3 processes.
- The Q3 times before indexing varied a lot (137 to 236 ms), so we use the median.
- Q1: the index on `(guest_id, check_in)` finds the 97 matching rows without reading the
  whole table.
- Q2: the index on `(check_in, room_id)` finds the 833 arrivals of that date (all hotels);
  the join with `room` then keeps hotel 1.
- Q3: `@>` asks whether an array contains values. A GIN index indexes the array elements;
  a B-tree does not support this operator. The gain is smaller because 5,000 rows
  (0.5% of the table) must still be fetched from the table.
- The single-process measurement leads to the same conclusion.

## Trade-off
| Index on `reservation` | Size | Origin |
|---|---|---|
| `reservation_pkey` | 21 MB | Primary key |
| `reservation_no_overlap` (GiST) | 57 MB | Overlap constraint |
| `idx_res_guest` | 21 MB | This study |
| `idx_res_checkin` | 21 MB | This study |
| `idx_res_requests` (GIN) | 1120 kB | This study |

The table itself is 98 MB. Our three indexes add about 43 MB (about 44% of the table size).
Indexes also add work to inserts and to some updates. We did not measure that write cost.

## Reproduce
Rebuild with `scripts/run_sql.sh --reset`, run `queries_before.sql`, apply `indexes.sql`,
then run `queries_after.sql`.

## Final version (with booking routines, audit trigger and RLS)
Measured on 2026-12-01 on a fresh build, median of 3 runs, same queries and indexes.
Superuser runs bypass RLS. Staff runs use `staff_h01_a` and return only hotel 1 rows,
so the two groups are not directly comparable. The audit trigger acts on writes only.

| Query | Superuser before | Superuser after | Staff before | Staff after |
|---|---|---|---|---|
| Q1 | 72.67 ms | 1.76 ms | 498.04 ms | 1.29 ms |
| Q2 | 67.56 ms | 1.61 ms | 372.95 ms | 2.00 ms |
| Q3 | 150.68 ms | 22.13 ms | 397.87 ms | 585.16 ms |

- Superuser plans use the same indexes as in the first study.
- Staff Q1 and Q2 use the B-tree indexes after indexing.
- Staff Q3 still does a Seq Scan: the array operator `@>` is not `LEAKPROOF`, so
  PostgreSQL cannot use it as an index condition before the RLS policy is checked.
  Integer and date equality are leakproof.
- We did not determine why staff Q3 was slower in the "after" runs.
- Possible solutions, not tested: a reviewed `SECURITY DEFINER` search function that
  checks the staff member's hotel itself.

## M1 booking routines (added by M1)
A separate study of the booking routines, on the same 1,000,000-row table: median of 9 runs,
full details in `m1_booking_performance.md` (script `m1_booking_performance.sql`).

| Study | What is measured | Time |
|---|---|---|
| 1  | Availability check, one room, free period | 0.67 ms |
| 1b | Availability check, one room, busy period | 0.11 ms |
| 2  | `search_available_rooms`, hotel of 250 rooms | 6.87 ms |
| 3a | 10,000 status updates with the audit trigger | 585 ms |
| 3b | The same updates without the trigger | 426 ms |

- The availability check uses `Index Scan using reservation_no_overlap`, the GiST index of the
  overlap constraint listed in the trade-off table above. It was not added by this study.
- The audit trigger alone costs about 146 ms for 10,000 rows (about 15 microseconds per row).
- This is the write cost of the trigger. It is different from the write cost of the three
  indexes above, which we did not measure.
