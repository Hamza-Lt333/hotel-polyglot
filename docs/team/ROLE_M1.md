# Role of Member M1: Booking Operations + MongoDB Reviews

Hotel Management System project. This file is for **M1** only.

## 0. Your responsibility

| File | Content |
|---|---|
| `sql/20_booking.sql` | `is_room_available`, `book_room`, `check_in`, `check_out`, `cancel_reservation`, `search_available_rooms`, and their execute privileges |
| `sql/21_audit_trigger.sql` | Trigger function and trigger |
| `tests/m1_concurrency.md` | Steps and results of the concurrent booking test |
| `tests/m1_check_out.sql` | Booking life cycle tests |
| `tests/m1_cancel_search.sql` | Cancellation and room search tests |
| `tests/m1_security_integration.sql`, `m1_security_output.txt` | M1 routines tested with M2 privileges and RLS, and the saved output |
| `mongo/reviews/seed.js` | Review generation |
| `mongo/reviews/queries.js` | At least 3 queries, including an aggregation |
| `performance/m1_booking_performance.sql`, `.md` | Your Part C study: availability check, room search, audit trigger cost |
| `docs/m1/report.md`, `slides.md`, `commands.md` | Your report and slide sections, and run commands |

**Do not wait for M2:** the reference data is enough for all your tests.

**Extra task at the start:** you create the repository and push the foundation:
1. On GitHub: a **Private** repository named `hotel-polyglot` with a README.
2. **Settings → Collaborators → Add people** to add M2, who accepts the invitation.
3. Clone it and copy the **contents** of the `hotel-polyglot` folder from the zip into it, including files starting with a dot. Put both role files in `docs/team/`.
4. Run `bash scripts/run_sql.sh`, check that `Done.` appears, then:
```bash
git add .
git status
git commit -m "Add project foundation"
git push origin main
```
(Complete the setup in section 2 before these steps.)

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
| 1 | `m1/booking` | Functions, procedures and concurrency test |
| 2 | `m1/audit` | The trigger |
| 3 | `m1/mongo-reviews` | MongoDB |
| 4 | `m1/performance-booking` | Performance study of your routines (Part C) |

### A. Starting each branch
```bash
git switch main
git pull origin main
git switch -c m1/booking
```
Change the name each time. `-c` means **create** a branch. To return to an existing one: `git switch m1/booking`.

If a new branch needs your previous work, merge the previous branch into `main` first.

### B. While working
```bash
git branch --show-current   # make sure you are not on main
git status
git diff                    # changes in tracked files (quit: q)
git add sql/20_booking.sql tests/m1_concurrency.md
git diff --staged
git commit -m "Describe what you did"
git push -u origin m1/booking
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
6. Tell M2 to read the changes.

### D. Rules
- Do not edit M2's files. If you find a bug in them, tell M2 so they can fix it.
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


## 3. Task 1: `is_room_available`
`is_room_available(p_room_id int, p_from date, p_to date) RETURNS boolean`

- Reject `NULL` values and `p_to <= p_from` with a clear message.
- Return `false` if the room does not exist or is in `maintenance`.
- Return `false` if a non-cancelled reservation overlaps the period:
```sql
daterange(check_in, check_out) && daterange(p_from, p_to)
```
- The range is `[)`, so a guest can check in on the day another checks out.

## 4. Task 2: `book_room` (the critical operation)
```sql
CREATE OR REPLACE PROCEDURE book_room(
    p_guest_id int, p_room_id int, p_staff_id int,
    p_from date, p_to date, p_requests text[],
    OUT p_reservation_id bigint
) LANGUAGE plpgsql AS $$
BEGIN
    -- write the steps here
END $$;
```
Steps **in this order**:
1. `SELECT ... FROM room WHERE room_id = p_room_id FOR UPDATE;` then check `FOUND`.
2. Check that the room is `active`.
3. Check that the staff member exists and belongs to **the same hotel** as the room.
4. Call `is_room_available`; if it returns `false`, use `RAISE EXCEPTION`.
5. Read `base_price` from `room_type` and store it in `nightly_rate`.
6. `INSERT ... RETURNING reservation_id INTO p_reservation_id;`
7. If `p_requests` is `NULL`, use `'{}'`.

Do not put `COMMIT` inside the procedure, so you can call it inside `BEGIN` during the test.

Call:
```sql
CALL book_room(1, 1, 1, '2030-01-01', '2030-01-05', ARRAY['late_checkin'], NULL);
```

## 5. Task 3: `check_in`, `check_out`, cancellation and room search
`check_in(p_reservation_id bigint)`
- Lock the reservation row with `FOR UPDATE`.
- Accept only the `confirmed` status.
- Reject if `current_date` is before `check_in`, or if `current_date >= check_out`.
- Change the status to `checked_in`.

To test the **success** case you need a reservation that covers today. This is an exception to the 2030 rule, so run it **by hand only, inside `BEGIN` then `ROLLBACK`** (do not put it in the `sql/` files):
```sql
BEGIN;
CALL book_room(1, 2, 1, current_date, current_date + 1, NULL, NULL);
-- use the number that was returned
CALL check_in(ID);
ROLLBACK;
```
After M2's data is merged, the room may be occupied today; pick another room of hotel 1.

### `check_out`
`check_out(p_reservation_id bigint)`
- Lock the reservation row with `FOR UPDATE`.
- Reject a reservation that does not exist.
- Accept only the `checked_in` status.
- Change the status to `checked_out`; the audit trigger logs it.
- Simplified business rule: the dates do not change, so a guest who leaves early still pays for the whole booked stay.
- It does not call `calculate_bill`; call that function separately to show the bill.

Life cycle: `confirmed` → `check_in` → `checked_in` → `check_out` → `checked_out`

Tests are in `tests/m1_check_out.sql`: check-out before check-in (rejected), the normal cycle (three audit rows once the audit trigger of Task 5 exists), and checking out twice (rejected). Everything is rolled back. Run it as a file, without `ON_ERROR_STOP`, because two errors are intentional:
```bash
docker exec -i advdb-postgres psql -U student -d hotel_db < tests/m1_check_out.sql
```

### `cancel_reservation`
`cancel_reservation(p_reservation_id bigint)`
- Lock the reservation row with `FOR UPDATE`.
- Reject a reservation that does not exist.
- Accept only the `confirmed` status.
- Change the status to `cancelled`; the audit trigger logs it.
- The room becomes available again for that period.

Life cycle: a `confirmed` reservation can also go to `cancelled`.

### `search_available_rooms`
`search_available_rooms(p_hotel_id int, p_from date, p_to date)` returns a table: `room_id, room_number, room_type, capacity, price`.
- A `LANGUAGE sql` function that reuses `is_room_available`.
- Staff must use it for **their own hotel only**: under RLS they do not see other hotels' reservations, so occupied rooms there may appear as available.
- It does not lock or reserve anything. `book_room` checks availability again after locking the room.
- It is granted to `app_write` and `admin` only.

```sql
SELECT * FROM search_available_rooms(1, '2030-05-01', '2030-05-05');
```

Tests are in `tests/m1_cancel_search.sql` (T4 and T5 raise errors on purpose, so run it without `ON_ERROR_STOP`):
```bash
docker exec -i advdb-postgres psql -U student -d hotel_db < tests/m1_cancel_search.sql
```

### Privileges (in `20_booking.sql`)
```sql
REVOKE ALL ON FUNCTION is_room_available(int, date, date) FROM PUBLIC;
REVOKE ALL ON PROCEDURE book_room(int, int, int, date, date, text[]) FROM PUBLIC;
REVOKE ALL ON PROCEDURE check_in(bigint) FROM PUBLIC;
REVOKE ALL ON PROCEDURE check_out(bigint) FROM PUBLIC;
REVOKE ALL ON PROCEDURE cancel_reservation(bigint) FROM PUBLIC;
REVOKE ALL ON FUNCTION search_available_rooms(int, date, date) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION is_room_available(int, date, date) TO app_read, app_write, admin;
GRANT EXECUTE ON PROCEDURE book_room(int, int, int, date, date, text[]) TO app_write, admin;
GRANT EXECUTE ON PROCEDURE check_in(bigint) TO app_write, admin;
GRANT EXECUTE ON PROCEDURE check_out(bigint) TO app_write, admin;
GRANT EXECUTE ON PROCEDURE cancel_reservation(bigint) TO app_write, admin;
GRANT EXECUTE ON FUNCTION search_available_rooms(int, date, date) TO app_write, admin;
```
Note that the `OUT` parameter is **not written** in these signatures.

⚠️ Under RLS, a staff member does not see other hotels' reservations, so `is_room_available` may return `true` for a room in another hotel. Do not rely on it outside the staff member's own hotel. `app_read` also needs a suitable RLS setup for its result to be correct, so coordinate this with M2 during integration. The table constraint still prevents overlaps.

## 6. Task 4: Concurrency test (`tests/m1_concurrency.md`)
After `--reset`, open two psql windows.

**Window A:**
```sql
BEGIN ISOLATION LEVEL READ COMMITTED;
CALL book_room(1, 10, 1, '2030-03-01', '2030-03-05', NULL, NULL);
-- do not COMMIT yet
```
**Window B:**
```sql
BEGIN ISOLATION LEVEL READ COMMITTED;
CALL book_room(2, 10, 1, '2030-03-03', '2030-03-07', NULL, NULL);
-- should wait
```
**A:** `COMMIT;`
**B:** an error saying the room is not available should appear. Then `ROLLBACK;`

Verify:
```sql
SELECT * FROM reservation WHERE room_id = 10 AND check_in >= '2030-01-01';
```
Expected result: **one** row. Record the commands, results and screenshots in the file.

**Other tests:** back-to-back booking (succeeds), reversed dates, non-existent room, staff from another hotel, room in maintenance (inside `BEGIN` then `ROLLBACK`).

**Explanation:** the problem is a phantom / write skew anomaly: two transactions both check that no reservation exists, then each inserts a row. Locking the room row (which always exists) makes them run one after the other. In `READ COMMITTED`, the next statement after the lock takes a new snapshot, so it sees A's reservation. The `EXCLUDE` constraint is an extra safety net even if someone inserts without the procedure. At higher isolation levels the snapshot may be stale, so we run this operation in `READ COMMITTED`.

## 7. Task 5: Audit trigger
- `AFTER INSERT OR UPDATE OF status ON reservation FOR EACH ROW`
- On INSERT: `old_status = NULL`.
- On UPDATE: log only if `OLD.status IS DISTINCT FROM NEW.status`.
- Do not fill `changed_by`; it defaults to `session_user`.
```sql
CREATE OR REPLACE FUNCTION log_reservation_status() RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    -- write the logic here
    RETURN NULL;
END $$;

DROP TRIGGER IF EXISTS trg_reservation_audit ON reservation;
-- then CREATE TRIGGER
```
Test inside `BEGIN ... ROLLBACK`: a booking creates one row, a status change creates a second one, and updating to the same status creates nothing.

## 8. Task 6: MongoDB reviews
Document model:
```js
{
  hotel_id: 1,
  guest_id: 7,
  type_id: 2,
  created_at: ISODate("2026-05-14"),
  ratings: { overall: 4, cleanliness: 5, service: 3 },
  comment: "Clean room",
  tags: ["quiet", "family"],
  reply: { text: "Thank you", replied_at: ISODate("2026-05-15") }   // optional
}
```
**`seed.js`:**
- Starts with `db.reviews.drop();` (this wipes the collection before rebuilding it).
- About **20000** documents, using a loop and `insertMany` in batches of 1000.
- `hotel_id` 1 to 20, `guest_id` 1 to 10000, `type_id` 1 to 5.
- Put `reply` in only some of them, and vary the values using the remainder `%` so results are reproducible.
- Do not add `reservation_id`.

**`queries.js`** (use `printjson(...)` so results are displayed):
1. Last 10 reviews of a hotel: `find` + `sort` + `limit`.
2. Poor cleanliness reviews with no reply: `"ratings.cleanliness": {$lte: 2}` and `reply: {$exists: false}`.
3. Aggregation: average `overall` and `cleanliness` plus count per hotel: `$group` then `$sort`.
4. (Optional) Most frequent tags: `$unwind` then `$group`.

**Justification (your part of the half page):** the review page reads ratings, comment and reply together; the data is nested and some fields are optional. In PostgreSQL you could use extra tables or JSONB, so explain the trade-off honestly. You lose foreign keys here: MongoDB does not check that the guest exists in PostgreSQL. The data is also synthetic and does not prove that the guest actually stayed.

## 9. Task 7: Performance study of your routines (Part C)
M2 does the main PostgreSQL tuning study. Your contribution measures your own code, in
`performance/m1_booking_performance.sql`. Run it on a fresh build (1,000,000 reservations):
```bash
for i in 1 2 3; do
  docker exec -i advdb-postgres psql -U student -d hotel_db < performance/m1_booking_performance.sql > performance/m1_run$i.txt 2>&1
done
grep -n "Execution Time\|Trigger trg" performance/m1_run*.txt
```
Repeat the loop three times (9 runs) and report the median. The script has three studies:
1. **Availability check:** the plan uses `Index Scan using reservation_no_overlap`, the GiST index created by the `EXCLUDE` constraint (not an index added by you).
2. **`search_available_rooms`:** one call of `is_room_available` per room (250 for a hotel).
3. **Audit trigger cost:** 10,000 status updates with and without the trigger, inside `BEGIN ... ROLLBACK`. Use the `Trigger ... time` line, because the two runs are separate executions.

Write the numbers you measured yourself in `performance/m1_booking_performance.md`, with the trade-off (small cost per write against a full audit log). Do not edit M2's performance files.

## 10. Report, slides and defense
Write: concurrency, functions and procedures, the trigger, the reviews design, the performance study, and the run commands in `commands.md`.

Expected questions (answer in your own words):
- Why lock `room` and not `reservation`?
- What happens without the lock? What is the role of `EXCLUDE`?
- What is the difference between a function and a procedure?
- What does `check_out` verify? What happens if a guest leaves early?
- Which reservations can be cancelled? What happens to the room afterwards?
- Why must staff search only their own hotel? Does the search guarantee that the booking will succeed?
- Why an `AFTER` trigger? Why `SECURITY DEFINER`, and what is its risk?
- What happens to the audit row on `ROLLBACK`?
- Why documents and not tables? Why not JSONB?
- Which index does the availability check use? Who created it? Why is it fast?
- How much does the audit trigger cost, and why do you accept it?
- Questions about M2's work: RLS, the materialized view, GIN, reading `EXPLAIN`.

## 11. Checklist
- [ ] Push the foundation and invite M2
- [ ] `is_room_available`
- [ ] `book_room`, `check_in`, `check_out` and privileges
- [ ] Life cycle tests (`tests/m1_check_out.sql`)
- [ ] `cancel_reservation`, `search_available_rooms` and their tests
- [ ] Security integration test (`tests/m1_security_integration.sql`)
- [ ] Documented concurrency test
- [ ] Tested audit trigger
- [ ] Reviews seed and at least 3 queries
- [ ] Performance study (`performance/m1_booking_performance.sql` and `.md`)
- [ ] `docs/m1/`
- [ ] All pull requests merged

## Final integration (together)
- [ ] Merge all branches into `main`
- [ ] Do a fresh `git clone` in another folder, then `bash scripts/run_sql.sh --reset`
- [ ] Load both MongoDB seed files and run both query files
- [ ] Repeat the concurrent booking test, and test `book_room` as a staff user (RLS)
- [ ] Re-measure performance on the final version, because the trigger and RLS were added (also re-run `performance/m1_booking_performance.sql` and update its numbers)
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

