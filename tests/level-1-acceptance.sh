#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

for command in node npm initdb pg_ctl createdb psql; do
  command -v "$command" >/dev/null || { printf 'Missing command %s\n' "$command" >&2; exit 1; }
done
node -e 'require.resolve("playwright")' || {
  printf 'Playwright is required. See docs/RELEASE-CANDIDATE.md for fixture setup.\n' >&2
  exit 1
}
port=${LEVEL1_ACCEPTANCE_PORT:-55471}
if [[ ! "$port" =~ ^[1-9][0-9]{3,4}$ ]] || ((port < 1024 || port > 65535)); then
  printf 'LEVEL1_ACCEPTANCE_PORT must be between 1024 and 65535.\n' >&2
  exit 1
fi

npm test
npm run build
node tests/browser.cjs
node tests/curriculum-browser.cjs

fixture=$(mktemp -d /tmp/academy-level-1.XXXXXX)
cleanup() {
  if pg_ctl -D "$fixture/data" status >/dev/null 2>&1; then
    pg_ctl -D "$fixture/data" -m fast -w stop >/dev/null
  fi
  rm -rf -- "$fixture"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

unset PGSERVICE PGSERVICEFILE PGOPTIONS
export PGHOST=localhost PGHOSTADDR=127.0.0.1 PGPORT="$port" PGUSER=academy_acceptance_owner
export PGDATABASE=academy_ci PGSSLMODE=disable PGCONNECT_TIMEOUT=5
PGPASSWORD=$(node -e 'process.stdout.write(require("node:crypto").randomBytes(24).toString("hex"))')
export PGPASSWORD
printf '%s\n' "$PGPASSWORD" >"$fixture/password"
initdb -D "$fixture/data" -U "$PGUSER" --auth-local=trust --auth-host=scram-sha-256 \
  --pwfile="$fixture/password" --no-locale >/dev/null
rm -- "$fixture/password"
if ! pg_ctl -D "$fixture/data" -l "$fixture/server.log" -o "-p $PGPORT -h 127.0.0.1 -k $fixture" -w start; then
  cat "$fixture/server.log" >&2
  exit 1
fi
actual_data=$(psql -X -At -v ON_ERROR_STOP=1 -d postgres -c 'show data_directory')
if [[ "$actual_data" != "$fixture/data" ]]; then
  printf 'Database identity did not match the disposable fixture.\n' >&2
  exit 1
fi

createdb --maintenance-db=postgres "$PGDATABASE"
psql -X -v ON_ERROR_STOP=1 -f tests/database-bootstrap.sql >/dev/null
migrations=(supabase/migrations/*.sql)
for migration in "${migrations[@]}"; do
  psql -X -v ON_ERROR_STOP=1 -f "$migration" >/dev/null
done
printf 'Replayed %s migrations in disposable PostgreSQL.\n' "${#migrations[@]}"
psql -X -v ON_ERROR_STOP=1 -f tests/database-integration.sql >/dev/null
printf 'Database integration checks passed.\n'
bash tests/database-concurrency.sh
