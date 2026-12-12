#!/bin/sh
# API + front no mesmo container; o Postgres roda em sensornest-db.
set -e

echo "[sensornest] Aplicando migrations..."
(cd /app/api && bunx prisma migrate deploy)

echo "[sensornest] Subindo API e front..."
(cd /app/api && exec bun run ./dist/src/main.js) &
API_PID=$!
bun /app/serve-web.ts &
WEB_PID=$!

stop_all() {
  kill $API_PID $WEB_PID 2>/dev/null || true
}
trap "stop_all; exit" INT TERM
wait -n || true
stop_all
wait
