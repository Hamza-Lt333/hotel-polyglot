# M2: data, reports, security, performance and room catalog

## Volume data
`sql/10_seed_volume.sql` generates synthetic data: 10,000 guests and 1,000,000
reservations (200 per room, one per 10-day slot, so stays never overlap), plus
service usage and payments. Check-outs end before 2028. Statuses depend on the
build date. Payment rule: some `checked_out` stays are paid once, in full
(`reservation_id % 5 = 0` card, `= 1` cash).

## Billing
`calculate_bill` returns nights x nightly rate plus services. Services are summed
in a separate query so that a join cannot repeat the room charge. A missing
reservation raises an error. A cancelled one costs 0 (simplified rule).

## Views
- `v_today_arrivals` uses `security_invoker`, so the caller's privileges and RLS apply.
- `mv_monthly_revenue` stores the room charge of `checked_out` stays per hotel and
  check-out month. It excludes services, is not the money collected, and changes only
  after `REFRESH`. It is granted to `admin` only because RLS does not filter it.

## Security
- Roles: `app_read` (read), `app_write` (read and booking operations), `admin`
  (manages data, not a superuser).
- RLS on `reservation`: staff see and change only their hotel's rows.
- The audit trigger function is `SECURITY DEFINER`, so users need no write access
  to the audit table.
- Tests (`tests/m2_security.sql`): branch isolation, rejected cross-hotel actions,
  and a full booking cycle by a staff user.

Limits: staff must search only their own hotel, because RLS hides other hotels' reservations.

Other limits: payments and `service_usage` are not filtered by hotel. `app_write` can read
all service usage, insert services or payments for another hotel, and change a room's
status (`UPDATE (status)` is needed for the row lock). `admin` was not given the
right to refresh the materialized view.

## Performance
Median of 3 runs, 1,000,000 reservations, default settings.

| Query | Before | After | Index |
|---|---|---|---|
| Guest history | 67.76 ms | 1.07 ms | B-tree (guest_id, check_in) |
| Hotel arrivals | 68.55 ms | 0.93 ms | B-tree (check_in, room_id) |
| Wheelchair requests | 158.30 ms | 20.93 ms | GIN (special_requests) |

Only the third query exceeded 100 ms before indexing, because scans ran in parallel.
The three indexes add about 43 MB to a 98 MB table. Write cost was not measured.
Re-measured on the final version: for a branch user under RLS, Q1 and Q2 use their indexes (1.29 and 2.00 ms), but Q3 cannot use the GIN index (585 ms) because the array operator is not leakproof.
Details: `performance/results.md`.

## NoSQL: room catalog
MongoDB stores one synthetic description per room (`_id` = `room_id`): amenities,
beds, and optional view and extras. It suits this data because the fields differ
between rooms and a room page reads the whole description at once. Queries use
`$all`, `$elemMatch` and an aggregation. The alternative is JSONB or junction tables
in PostgreSQL, which would keep one database and allow joins. With MongoDB we lose
foreign keys and automatic consistency between the two databases. Price and status
are therefore not copied: PostgreSQL is their only source.

## What we would change
- Extend RLS to payments and service usage.
- Check the consistency between catalog IDs and rooms automatically.

## Sources and assistance
Code and text were prepared with help from Claude (Anthropic) and the team role
files, then run and checked in the lab.
