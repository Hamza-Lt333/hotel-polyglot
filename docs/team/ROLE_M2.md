# Role of Member M2: Data, Reports, Security, Performance + MongoDB Catalog

Hotel Management System project. This file is for **M2** only.

## 0. Your responsibility

| File | Content |
|---|---|
| `sql/10_seed_volume.sql` | Volume data |
| `sql/30_billing.sql` | `calculate_bill` |
| `sql/31_views.sql` | View and materialized view |
| `sql/40_security.sql` | GRANT/REVOKE and RLS |
| `tests/m2_security.sql` | Security tests |
| `performance/` | `queries_before.sql`, `indexes.sql`, `queries_after.sql`, `results.md` |
| `mongo/catalog/` | `seed.js`, `queries.js` |
| `README.md`, `docs/m2/` | Run instructions, and your report and slide sections |

**Do not wait for M1:** your files do not call M1's routines. You only need M1 to push the foundation files. Remember to accept the GitHub invitation.

## 1. Shared rules (the contract)

| Rule | Value |
|---|---|
| PostgreSQL database | `hotel_db` (user `student`) |
| MongoDB database | `hotel` |
| Hotels | 1–20 |
| Room types | 1–5: Single, Double, Twin, Family, Suite |
| Rooms | 1–5000. Rooms of hotel `h`: from `(h-1)*250+1` to `h*250` |
| Type of the n-th room in a hotel | `1 + (n-1) % 5` |
| Guests | 1–20 in the reference data; M2 extends them to 10000 |
| Staff of hotel `h` | `2h-1` receptionist, `2h` manager |
| Usernames | like `staff_h01_a` and `staff_h01_b` |
| Services | 1–5 |
| M2 volume data | ends before 2028 |
| M1 tests | from 2030 onwards |

### Privileges (the agreement between both parts)
- `book_room`, `check_in`, `check_out`, `cancel_reservation` and `search_available_rooms` stay **SECURITY INVOKER** (the default), so that RLS applies to them.
- Each member grants `EXECUTE` on their own routines, after a `REVOKE` from `PUBLIC`, because PostgreSQL grants it to everyone by default.
- `SELECT ... FOR UPDATE` on `room` requires the `UPDATE` privilege on at least one column. So M2 grants `UPDATE (status) ON room` to `app_write`. This also lets that role change the room status, so mention this trade-off.
- The audit function is **SECURITY DEFINER** with a fixed `search_path`, so users need no write privilege on the audit table.

## 2. First-time setup

Install: Docker Desktop, Git (with Git Bash) and VS Code. Type all commands in **Git Bash**.

```bash
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
git clone https://github.com/USERNAME/hotel-polyglot.git
cd hotel-polyglot
```

Replace `USERNAME`. Use the same email as your GitHub account. If Git asks you to sign in, use the browser window that opens. If it asks for a password in the terminal, your account password will not work; you need a Personal Access Token.

**Do not clone before M1 has pushed the foundation files.** If you already did, run `git pull origin main`.

### Starting the lab
From the **lab folder** (the one containing `docker-compose.yml`):
```bash
docker compose --profile sql --profile doc up -d
docker compose ps
```
Wait until postgres is `healthy`. Then, from the **project folder**:
```bash
bash scripts/run_sql.sh          # first time
bash scripts/run_sql.sh --reset  # rebuild hotel_db only
```
⚠️ `--reset` deletes everything in `hotel_db`, including data you inserted by hand.

### Useful commands
```bash
# Open psql  (quit: \q)
docker exec -it advdb-postgres psql -U student -d hotel_db

# Run one SQL file
docker exec -i advdb-postgres psql -v ON_ERROR_STOP=1 -U student -d hotel_db < PATH/file.sql

# Open MongoDB  (quit: exit)
docker exec -it advdb-mongo mongosh -u student -p student --authenticationDatabase admin hotel

# Run a MongoDB file
docker exec -i advdb-mongo mongosh --quiet -u student -p student --authenticationDatabase admin hotel < PATH/file.js

# When something goes wrong
docker logs --tail 50 advdb-postgres
```
Inside psql: `\dt` lists tables, `\d reservation` describes a table, `\df` lists functions, `\dv` views, `\dm` materialized views.

If port 5432 is already in use, another PostgreSQL is probably running on your machine. Stop it and try again; do not edit the lab file.

## Working with GitHub

### Your branches
| Order | Branch | Content |
|---|---|---|
| 1 | `m2/seed-performance` | Volume data and performance study |
| 2 | `m2/billing-views-security` | Billing, views and security |
| 3 | `m2/mongo-catalog` | MongoDB |

### A. Starting each branch
```bash
git switch main
git pull origin main
git switch -c m2/seed-performance
```
Change the name each time. `-c` means **create** a branch. To return to an existing one: `git switch m2/seed-performance`.

If a new branch needs your previous work, merge the previous branch into `main` first.

### B. While working
```bash
git branch --show-current   # make sure you are not on main
git status
git diff                    # changes in tracked files (quit: q)
git add sql/10_seed_volume.sql performance/
git diff --staged
git commit -m "Describe what you did"
git push -u origin m2/seed-performance
```
After the first push, `git push` is enough. Make a small commit after each working piece. `git add` only accepts files that exist, so adjust the names to what you created.

### C. Merging
1. Test from a clean state: `bash scripts/run_sql.sh --reset`, and run the MongoDB files if you changed them.
2. Bring in the latest `main`, then test again:
```bash
git fetch origin
git merge origin/main
git push
```
If Git opens the Vim editor for the merge message, type `:wq` then Enter.

3. On GitHub: **Pull requests → New pull request**, choose **base: main** and **compare: your branch**.
4. **Create pull request**, then **Merge pull request**, then **Confirm merge**.
5. Locally:
```bash
git switch main
git pull origin main
```
6. Tell M1 to read the changes.

### D. Rules
- Do not edit M1's files. If you find a bug in them, tell M1 so they can fix it.
- Do not change `01_schema.sql` or `02_reference.sql` on your own. Agree first, then one person edits it in a small branch such as `shared/schema-fix` and merges it, then both pull `main`.
- Do not use `git push --force` or `git reset --hard`.
- Do not push `.env` files or real passwords.

### E. Troubleshooting
**You edited files while on `main` and have not committed:**
```bash
git switch -c fix/my-work
```
Your changes move with you. (If you committed on `main` but did not push, the same command saves the commit in a new branch; get help before fixing `main`.)

**Push rejected because the remote is newer:**
```bash
git pull --no-rebase origin BRANCH_NAME
git push
```

**Conflict:** run `git status` to find the file. In VS Code you will see the markers `<<<<<<<`, `=======` and `>>>>>>>`. Choose the correct content (agree together), delete the markers, test, then:
```bash
git add FILE
git commit
```
To cancel the merge before finishing it: `git merge --abort`.


## 3. Task 1: Volume data
Create `sql/10_seed_volume.sql`. This is a starting point; **understand every line of it**:
```sql
-- Guests 21..10000
INSERT INTO guest (guest_id, first_name, last_name, email)
SELECT i, 'Guest', 'Gen' || i, 'guest' || i || '@example.com'
FROM generate_series(21, 10000) AS i;
SELECT setval(pg_get_serial_sequence('guest', 'guest_id'), 10000);

-- 40 stays per room = 200,000 rows. One stay per 50-day slot: no overlap.
-- Offset (0..45) + length (1..4) never exceeds the slot.
-- For 1,000,000 rows: 200 slots, step 10, and offset % 6.
INSERT INTO reservation (guest_id, room_id, created_by, check_in, check_out,
                         nightly_rate, status, special_requests)
SELECT 1 + (r.room_id * 31 + s.n * 17) % 10000,
       r.room_id,
       2 * r.hotel_id - 1,
       d.d_in,
       d.d_out,
       t.base_price,
       CASE
           WHEN (r.room_id + s.n) % 20 = 0 THEN 'cancelled'
           WHEN d.d_out <= current_date    THEN 'checked_out'
           WHEN d.d_in  <= current_date    THEN 'checked_in'
           ELSE 'confirmed'
       END,
       CASE
           WHEN (r.room_id + s.n * 7) % 200 = 0 THEN ARRAY['wheelchair']
           WHEN (r.room_id + s.n) % 10 = 0      THEN ARRAY['late_checkin']
           ELSE '{}'::text[]
       END
FROM room r
JOIN room_type t USING (type_id)
CROSS JOIN generate_series(0, 40 - 1) AS s(n)
CROSS JOIN LATERAL (
    SELECT DATE '2022-01-01' + s.n * 50 + r.room_id % 46 AS d_in,
           DATE '2022-01-01' + s.n * 50 + r.room_id % 46
               + 1 + (r.room_id + s.n) % 4 AS d_out
) AS d;

ANALYZE;
```
Then add yourself:
- `service_usage`: for some of the non-cancelled reservations, copying `price` into `unit_price`.
- `card_payment` and `cash_payment`: for some of the reservations. Insert into the child, not into `payment`. The amounts are synthetic, so define their rule and state it.

Verify:
```sql
SELECT count(*), min(check_in), max(check_out) FROM reservation;
SELECT status, count(*) FROM reservation GROUP BY status;
SELECT count(*) FROM reservation WHERE special_requests @> ARRAY['wheelchair'];
```
Statuses depend on the build date (`current_date`), so their counts may differ from one day to another.

## 4. Task 2: Performance study
| # | Query |
|---|---|
| Q1 | A guest's booking history: `WHERE guest_id = ... ORDER BY check_in DESC` |
| Q2 | Arrivals at a hotel on a date: join with `room`, filter on `hotel_id` and `check_in` |
| Q3 | `WHERE special_requests @> ARRAY['wheelchair']` |

For Q2, choose a date that actually returns rows.

Each query in `queries_before.sql` looks like this:
```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT * FROM reservation WHERE guest_id = 42 ORDER BY check_in DESC;
```
`queries_after.sql` contains **exactly the same queries**.

`indexes.sql` (suggestions that the measurements must prove):
```sql
CREATE INDEX idx_res_guest    ON reservation (guest_id, check_in);
CREATE INDEX idx_res_checkin  ON reservation (check_in, room_id);
CREATE INDEX idx_res_requests ON reservation USING gin (special_requests);
ANALYZE reservation;
```
Measuring (from the project folder):
```bash
bash scripts/run_sql.sh --reset
docker exec -i advdb-postgres psql -U student -d hotel_db < performance/queries_before.sql > performance/before.txt 2>&1
docker exec -i advdb-postgres psql -v ON_ERROR_STOP=1 -U student -d hotel_db < performance/indexes.sql
docker exec -i advdb-postgres psql -U student -d hotel_db < performance/queries_after.sql > performance/after.txt 2>&1
```
- Run each measurement file several times (for example 3), take the median, and use the same method before and after.
- The project sheet requires the query to be visibly slow before indexing (a Seq Scan taking hundreds of milliseconds). If it is not, scale up to one million (`generate_series(0, 200 - 1)`, and replace `50` with `10` and `46` with `6` in both places) and measure again. Timing depends on your machine.
- "Before" means without your own indexes. The PK, UNIQUE and the GiST index of the overlap constraint do exist, so mention that.
- Do not put `indexes.sql` inside `sql/`.

Measuring the trade-off:
```sql
SELECT indexrelname, pg_size_pretty(pg_relation_size(indexrelid))
FROM pg_stat_user_indexes WHERE relname = 'reservation';
```
Table for `results.md`:

| Query | Plan before | Time before | Plan after | Time after |
|---|---|---|---|---|
| Q1 | | | | |
| Q2 | | | | |
| Q3 | | | | |

Do not write numbers you did not measure. If PostgreSQL does not use an index, explain why (for example selectivity).

## 5. Task 3: `calculate_bill`
`calculate_bill(p_reservation_id bigint) RETURNS numeric`
- Amount = `(check_out - check_in) * nightly_rate` + sum of `quantity * unit_price`.
- Use `COALESCE` when there are no services.
- Compute services in a separate query or subquery, so a join does not repeat the room charge.
- Non-existent reservation: `RAISE EXCEPTION`. Cancelled reservation: return 0 (a simplified business rule; state it).
- Test inside `BEGIN ... ROLLBACK` with a reservation whose result you know in advance.

At the end of the file:
```sql
REVOKE ALL ON FUNCTION calculate_bill(bigint) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION calculate_bill(bigint) TO app_read, app_write, admin;
```

## 6. Task 4: Views
- `v_today_arrivals`: reservations with `check_in = current_date` and status `confirmed` or `checked_in`, with the guest name, room number and hotel. Create it with:
```sql
CREATE VIEW v_today_arrivals WITH (security_invoker = true) AS
SELECT ... ;
```
Without `security_invoker`, the view uses its owner's privileges and may **bypass RLS**.

- `mv_monthly_revenue`: per hotel and month. For simplicity: the **room charge** of `checked_out` reservations, assigned to the check-out month. Name and define it clearly, because it is not the money actually collected.
```sql
CREATE UNIQUE INDEX ON mv_monthly_revenue (hotel_id, month);
REFRESH MATERIALIZED VIEW mv_monthly_revenue;
```
This index is part of the view design, not one of the performance study indexes. A materialized view **does not apply RLS** for the user reading it, so do not grant it to branch staff. Grant it to `admin` only.

## 7. Task 5: Security
The roles `app_read`, `app_write` and `admin` are created in `00_roles.sql`. Here the name `admin` does not mean superuser.

| Role | Suggested privileges |
|---|---|
| `app_read` | `SELECT` on the tables needed for reading, and on `v_today_arrivals` |
| `app_write` | Same read access, `INSERT, UPDATE` on `reservation`, `INSERT` on `service_usage`, `card_payment` and `cash_payment`, `UPDATE (status)` on `room` |
| `admin` | Manage data in all tables, and `SELECT` on the views |

- Do not give `app_write` write access to `reservation_audit`.
- The payment tables use an inherited sequence:
```sql
GRANT USAGE ON SEQUENCE payment_payment_id_seq TO app_write, admin;
```
- IDENTITY columns do not need this grant for normal inserts.
- If `admin` uses the materialized view and wants to `REFRESH` it, that requires ownership (or the `MAINTAIN` privilege in PostgreSQL 17 and later).

Test users (roles are shared across the cluster, so check that they exist first). The password is for the lab only:
```sql
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'staff_h01_a') THEN
        CREATE ROLE staff_h01_a LOGIN PASSWORD 'demo_only';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'staff_h02_a') THEN
        CREATE ROLE staff_h02_a LOGIN PASSWORD 'demo_only';
    END IF;
END $$;
GRANT app_write TO staff_h01_a, staff_h02_a;
```
RLS:
```sql
ALTER TABLE reservation ENABLE ROW LEVEL SECURITY;

CREATE POLICY reservation_branch ON reservation
    FOR ALL TO app_read, app_write
    USING (EXISTS (
        SELECT 1 FROM room r JOIN staff s ON s.hotel_id = r.hotel_id
        WHERE r.room_id = reservation.room_id
          AND s.db_username = current_user))
    WITH CHECK (EXISTS (
        SELECT 1 FROM room r JOIN staff s ON s.hotel_id = r.hotel_id
        WHERE r.room_id = reservation.room_id
          AND s.db_username = current_user));

CREATE POLICY reservation_admin ON reservation
    FOR ALL TO admin USING (true) WITH CHECK (true);
```
- The policy requires the user to have `SELECT` on `room` and `staff`.
- An `app_read` member who is not listed in `staff` sees no reservations. This is intended, so explain it.
- Design limit: RLS is on `reservation` only, so the payment tables and `service_usage` are not filtered by branch. State this, or do not grant branch staff read access to them.

`tests/m2_security.sql`:
```sql
SET ROLE staff_h01_a;
SELECT count(*) FROM reservation;                           -- branch 1 only
SELECT count(*) FROM reservation WHERE room_id > 250;       -- 0
SELECT count(*) FROM reservation_audit;                     -- permission denied
RESET ROLE;
```
Add: an `INSERT` attempt for a room in another hotel (must be rejected), and a test with `staff_h02_a`. Do not use `ON_ERROR_STOP` with this file, because some errors are intentional. `student` is a superuser in this setup and bypasses RLS, which is why we use `SET ROLE`.

### Booking life cycle with a staff user
M1's `check_out` changes a `checked_in` reservation to `checked_out`. Add this block to `tests/m2_security.sql` (it needs M1's routines and the audit trigger from `main`, plus your privileges and RLS):
```sql
BEGIN;
-- as student: a reservation in hotel 2
CALL book_room(1, 251, 3, '2040-01-01', '2040-01-02', NULL, NULL) \gset other_

SET ROLE staff_h01_a;

-- another hotel: both must be rejected ("does not exist", because RLS hides the row)
SAVEPOINT s1;
CALL check_in(:other_p_reservation_id);
ROLLBACK TO SAVEPOINT s1;
CALL check_out(:other_p_reservation_id);
ROLLBACK TO SAVEPOINT s1;

-- own hotel: the whole cycle must succeed
SELECT room_id AS room FROM room
WHERE hotel_id = 1
  AND is_room_available(room_id, current_date, current_date + 1)
ORDER BY room_id LIMIT 1 \gset
CALL book_room(1, :room, 1, current_date, current_date + 1, NULL, NULL) \gset own_
CALL check_in(:own_p_reservation_id);
CALL check_out(:own_p_reservation_id);
SELECT status FROM reservation
WHERE reservation_id = :own_p_reservation_id;   -- checked_out

ROLLBACK;
```
Do not use `currval` after `SET ROLE`: it needs a privilege on the sequence. Here `\gset` stores the ID returned by `book_room`. Run the test as a file, not by pasting it into psql.

### Cancellation and room search with a staff user
M1 added `cancel_reservation(reservation_id)` and the function `search_available_rooms(hotel_id, from, to)`; both are granted to `app_write` and `admin`. Add this block to `tests/m2_security.sql`:
```sql
BEGIN;
-- as student: a reservation in hotel 2
CALL book_room(1, 251, 3, '2040-03-01', '2040-03-02', NULL, NULL) \gset other_

SET ROLE staff_h01_a;

-- own hotel: search, book, cancel
SELECT room_id AS room
FROM search_available_rooms(1, '2040-03-01', '2040-03-02') LIMIT 1 \gset
CALL book_room(1, :room, 1, '2040-03-01', '2040-03-02', NULL, NULL) \gset own_
CALL cancel_reservation(:own_p_reservation_id);
SELECT status FROM reservation
WHERE reservation_id = :own_p_reservation_id;   -- cancelled

-- another hotel: must be rejected ("does not exist")
CALL cancel_reservation(:other_p_reservation_id);

ROLLBACK;
```
The last call raises an error on purpose. Limit: staff must search only their own hotel, because RLS hides other hotels' reservations and their occupied rooms may appear as available.

## 8. Task 6: MongoDB room catalog
One document per room (**5000**):
```js
{
  _id: 5,                 // room_id
  hotel_id: 1,
  type_id: 5,
  title: "Suite",
  amenities: ["wifi", "tv", "jacuzzi"],
  beds: [ { kind: "king", count: 1 } ],
  view: "sea",            // optional
  extras: { jacuzzi: { seats: 2 } }   // optional, depends on the type
}
```
- `seed.js` starts with `db.room_catalog.drop();` then `insertMany`.
- `n` from 1 to 250: `_id = (hotel_id - 1) * 250 + n` and `type_id = 1 + (n - 1) % 5`.
- Do not copy the price or the room status; their source is PostgreSQL. The catalog is for description only, and its amenities are synthetic data.

`queries.js` (at least 3, with `printjson`):
1. Rooms of a hotel that have both `wifi` and `jacuzzi`: `amenities: {$all: [...]}`.
2. Rooms with a given bed kind: `$elemMatch`.
3. Aggregation: most common amenities per hotel: `$unwind` then `$group` then `$sort`.

**Justification:** amenities differ between rooms, and the page reads the whole room description at once. The alternative is JSONB or junction tables. You lose foreign keys and automatic consistency with PostgreSQL.

## 9. README, report and defense
In `README.md`: requirements, run and from-scratch build commands, MongoDB loading, performance commands, and M1's commands from `docs/m1/commands.md`, including `check_out`, `cancel_reservation`, `search_available_rooms`, `tests/m1_check_out.sql`, `tests/m1_cancel_search.sql` and `tests/m1_security_integration.sql`.

Expected questions:
- Difference between a view and a materialized view? When do you `REFRESH`?
- Difference between GRANT and RLS? Between `USING` and `WITH CHECK`?
- Who bypasses RLS?
- Why GIN for the array and not B-tree?
- Difference between Seq Scan, Index Scan and Bitmap Scan?
- What is the cost of indexes?
- Why not combine services and room charge in a single join?
- Questions about M1's work: the lock, concurrency, `check_out`, cancellation, room search, the trigger.

## 10. Checklist
- [ ] Volume data
- [ ] Before and after measurements, with GIN and a trade-off
- [ ] `calculate_bill`
- [ ] View and materialized view
- [ ] Roles, privileges, RLS and tests
- [ ] MongoDB catalog and at least 3 queries
- [ ] README and `docs/m2/`
- [ ] All pull requests merged
- [ ] (Bonus) Citus: ask the professor first, because the compose file you have has no citus profile

## Final integration (together)
- [ ] Merge all branches into `main`
- [ ] Do a fresh `git clone` in another folder, then `bash scripts/run_sql.sh --reset`
- [ ] Load both MongoDB seed files and run both query files
- [ ] Repeat the concurrent booking test, and test `book_room` as a staff user (RLS)
- [ ] Re-measure performance on the final version, because the trigger and RLS were added
- [ ] Test a build from scratch after `down -v` (from the lab folder):

```bash
docker compose --profile sql --profile doc down -v
docker compose --profile sql --profile doc up -d
```
⚠️ This **wipes the lab data** of both services, including your other TP work. Back up what you need first.

- [ ] Combine `docs/m1` and `docs/m2` into one report (about 8–15 pages): domain, ER diagram, design justifications, concurrency, security, NoSQL (half-page justification), performance, and what you would change
- [ ] One slide deck (about 10–15 slides)
- [ ] Each member explains **all** their code to the other, then rehearse the demo
- [ ] Cite external sources. The project sheet says that code you cannot explain scores as missing

