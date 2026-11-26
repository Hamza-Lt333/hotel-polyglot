# Hotel Management System (UEF11 final project)

Requires the course lab (container `advdb-postgres`).

1. From the lab folder: `docker compose --profile sql --profile doc up -d`
2. Wait until `docker compose ps` shows postgres as healthy.
3. From this folder: `bash scripts/run_sql.sh`

To rebuild only this project's database: `bash scripts/run_sql.sh --reset`
