#!/usr/bin/env bash
# Usage:
#   bash scripts/run_sql.sh           build the database (first time)
#   bash scripts/run_sql.sh --reset   drop hotel_db only, then rebuild
set -euo pipefail

CONTAINER=advdb-postgres
PG_USER=student
DB=hotel_db
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

run_psql() {
  docker exec -i "$CONTAINER" psql -q -v ON_ERROR_STOP=1 -U "$PG_USER" "$@"
}

if [[ "${1:-}" == "--reset" ]]; then
  run_psql -d advdb -c "DROP DATABASE IF EXISTS $DB WITH (FORCE)"
fi

exists=$(run_psql -d advdb -tAc "SELECT 1 FROM pg_database WHERE datname = '$DB'")
if [[ "$exists" == "1" ]]; then
  echo "$DB already exists. Use --reset to rebuild it." >&2
  exit 1
fi
run_psql -d advdb -c "CREATE DATABASE $DB"

for file in "$ROOT"/sql/*.sql; do
  echo "Running: $(basename "$file")"
  run_psql -d "$DB" < "$file"
done
echo "Done."
