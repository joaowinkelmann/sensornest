#!/bin/sh
# Postgres interno + API + front no mesmo container (padrão portfolio/wiicode).
set -e

PGDATA=/var/lib/postgresql/data
POSTGRES_USER=${POSTGRES_USER:-postgres}
POSTGRES_PASSWORD=${POSTGRES_PASSWORD:-postgres}
URL_DB=$(echo "${DATABASE_URL:-}" | sed 's|.*/||; s|?.*||')
POSTGRES_DB=${POSTGRES_DB:-${URL_DB:-sensornest}}

as_pg() {
  su postgres -c "$1"
}

mkdir -p /run/postgresql
chown postgres:postgres /run/postgresql

if [ ! -s "$PGDATA/PG_VERSION" ]; then
  echo "[sensornest] Inicializando postgres interno (db: $POSTGRES_DB)..."
  mkdir -p "$PGDATA"
  chown postgres:postgres "$PGDATA"
  as_pg "initdb -D $PGDATA" >/dev/null
fi

as_pg "pg_ctl -D $PGDATA -l /tmp/pg.log -o '-c listen_addresses=localhost' start" || {
  echo "[sensornest] pg_ctl falhou. Log do postgres:"
  cat /tmp/pg.log
  exit 1
}

for i in $(seq 1 30); do
  pg_isready -h localhost -U "$POSTGRES_USER" 2>/dev/null && break
  sleep 1
done
pg_isready -h localhost -U "$POSTGRES_USER"

as_pg "psql -h localhost -v ON_ERROR_STOP=1 -c \"ALTER USER $POSTGRES_USER PASSWORD '$POSTGRES_PASSWORD'\"" >/dev/null
as_pg "psql -h localhost -v ON_ERROR_STOP=1 -tc \"SELECT 1 FROM pg_database WHERE datname='$POSTGRES_DB'\" | grep -q 1 || createdb -h localhost -O $POSTGRES_USER $POSTGRES_DB"

echo "[sensornest] Aplicando migrations..."
(cd /app/api && bunx prisma migrate deploy)

echo "[sensornest] Subindo API e front..."
(cd /app/api && bun run ./dist/src/main.js) &
API_PID=$!
bun /app/serve-web.ts &
WEB_PID=$!

stop_all() {
  kill $API_PID $WEB_PID 2>/dev/null
  as_pg "pg_ctl -D $PGDATA stop -m fast" >/dev/null 2>&1 || true
}
trap "stop_all; exit" INT TERM
wait -n
stop_all
wait
