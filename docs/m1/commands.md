# M1 commands

Run from the project folder, unless stated otherwise.

## Start the lab (from the lab folder)
```bash
docker compose --profile sql --profile doc up -d
docker compose --profile sql --profile doc ps
```
Wait until postgres is `healthy`.

## Build PostgreSQL
```bash
bash scripts/run_sql.sh --reset
```
This drops and rebuilds `hotel_db` only. On a new server, `bash scripts/run_sql.sh` is enough.

## Tests
Some tests raise errors on purpose, so they run without `ON_ERROR_STOP`.
Each file ends with `ROLLBACK`.
```bash
docker exec -i advdb-postgres psql -U student -d hotel_db < tests/m1_check_out.sql
docker exec -i advdb-postgres psql -U student -d hotel_db < tests/m1_cancel_search.sql
docker exec -i advdb-postgres psql -U student -d hotel_db < tests/m1_security_integration.sql
```
`m1_check_out.sql` and `m1_security_integration.sql` need a room of hotel 1 that is free today.

## Concurrency demo
Follow `tests/m1_concurrency.md` with two sessions:
```bash
docker exec -it advdb-postgres psql -U student -d hotel_db
```
The demo commits one reservation. Rebuild with `--reset` before repeating it.

## Performance study
Run on a fresh build. It uses `ROLLBACK`, so it changes no data.
```bash
docker exec -i advdb-postgres psql -U student -d hotel_db < performance/m1_booking_performance.sql
```
We ran it 9 times (3 batches of 3) and report the median. Analysis: `performance/m1_booking_performance.md`.

## MongoDB reviews
`seed.js` drops and rebuilds the `reviews` collection.
```bash
docker cp mongo/reviews/seed.js advdb-mongo:/tmp/seed.js
docker exec advdb-mongo mongosh --quiet -u student -p student --authenticationDatabase admin hotel /tmp/seed.js
docker cp mongo/reviews/queries.js advdb-mongo:/tmp/queries.js
docker exec advdb-mongo mongosh --quiet -u student -p student --authenticationDatabase admin hotel /tmp/queries.js
```
Expected after seeding: `Reviews inserted: 20000`.
