# Hotel Management System (polyglot persistence)

PostgreSQL (`hotel_db`) holds the transactional data. MongoDB (`hotel`) holds
descriptive and document data. Advanced Databases (UEF11) capstone.

## Requirements
- Docker Desktop and Git
- The course lab (folder with `docker-compose.yml`): containers `advdb-postgres` and `advdb-mongo`

## Start the lab (from the lab folder)
```
docker compose --profile sql --profile doc up -d
docker compose ps
```
Wait until postgres is `healthy`.

## Build PostgreSQL (from the project folder)
PowerShell:
```powershell
& "C:\Program Files\Git\bin\bash.exe" scripts/run_sql.sh --reset
```
Bash:
```bash
bash scripts/run_sql.sh --reset
```
`--reset` drops and rebuilds `hotel_db`. It runs every file in `sql/` in order and
loads 1,000,000 reservations, so it takes a few minutes.

## Tests
Some errors are intentional. The comments in each file say which.
```
docker cp tests/m1_check_out.sql advdb-postgres:/tmp/
docker cp tests/m2_billing.sql advdb-postgres:/tmp/
docker cp tests/m2_views.sql advdb-postgres:/tmp/
docker cp tests/m2_security.sql advdb-postgres:/tmp/
docker exec advdb-postgres psql -U student -d hotel_db -f /tmp/m1_check_out.sql
docker exec advdb-postgres psql -U student -d hotel_db -f /tmp/m2_billing.sql
docker exec advdb-postgres psql -U student -d hotel_db -f /tmp/m2_views.sql
docker exec advdb-postgres psql -U student -d hotel_db -f /tmp/m2_security.sql
```
The concurrent booking test is manual: see `tests/m1_concurrency.md`.

## Booking routines (M1)
`is_room_available`, `book_room`, `check_in`, `check_out`
(`sql/20_booking.sql`), audit trigger (`sql/21_audit_trigger.sql`).
```sql
CALL book_room(1, 1, 1, current_date, current_date + 1, NULL, NULL);
CALL check_in(<reservation_id>);
CALL check_out(<reservation_id>);
```
The room must be free on those dates.

## Load MongoDB
```
docker cp mongo/catalog/seed.js advdb-mongo:/tmp/catalog_seed.js
docker cp mongo/catalog/queries.js advdb-mongo:/tmp/catalog_queries.js
docker cp mongo/reviews/seed.js advdb-mongo:/tmp/reviews_seed.js
docker cp mongo/reviews/queries.js advdb-mongo:/tmp/reviews_queries.js
docker exec advdb-mongo mongosh --quiet -u student -p student --authenticationDatabase admin hotel --file /tmp/catalog_seed.js
docker exec advdb-mongo mongosh --quiet -u student -p student --authenticationDatabase admin hotel --file /tmp/catalog_queries.js
docker exec advdb-mongo mongosh --quiet -u student -p student --authenticationDatabase admin hotel --file /tmp/reviews_seed.js
docker exec advdb-mongo mongosh --quiet -u student -p student --authenticationDatabase admin hotel --file /tmp/reviews_queries.js
```

## Performance study
Start from a fresh build (no study indexes).
```
docker cp performance/queries_before.sql advdb-postgres:/tmp/
docker cp performance/indexes.sql advdb-postgres:/tmp/
docker cp performance/queries_after.sql advdb-postgres:/tmp/
docker exec advdb-postgres psql -U student -d hotel_db -f /tmp/queries_before.sql
docker exec advdb-postgres psql -v ON_ERROR_STOP=1 -U student -d hotel_db -f /tmp/indexes.sql
docker exec advdb-postgres psql -U student -d hotel_db -f /tmp/queries_after.sql
```
Results and analysis: `performance/results.md`.

### M1 booking performance study
Run it on a fresh build (1,000,000 reservations). It changes nothing: the updates run
inside `ROLLBACK`, and the audit trigger is enabled again at the end.
```
docker cp performance/m1_booking_performance.sql advdb-postgres:/tmp/
docker exec advdb-postgres psql -U student -d hotel_db -f /tmp/m1_booking_performance.sql
```
It measures the availability check, `search_available_rooms` and the cost of the
audit trigger. Results and analysis: `performance/m1_booking_performance.md`.

The lab test users and passwords in `sql/40_security.sql` are for the lab only.

## Cancellation and room search (M1)
`cancel_reservation(reservation_id)` cancels a confirmed reservation.
`search_available_rooms(hotel_id, from, to)` returns the free rooms of a hotel.
Staff must search only their own hotel: RLS hides other hotels' reservations, so
occupied rooms there may appear free. Tests: `tests/m1_cancel_search.sql`.

Run M1's additional tests:
```
docker cp tests/m1_cancel_search.sql advdb-postgres:/tmp/
docker cp tests/m1_security_integration.sql advdb-postgres:/tmp/
docker exec advdb-postgres psql -U student -d hotel_db -f /tmp/m1_cancel_search.sql
docker exec advdb-postgres psql -U student -d hotel_db -f /tmp/m1_security_integration.sql
```
