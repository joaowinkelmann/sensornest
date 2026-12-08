# SensorNest: API (NestJS) + front (Vue/Quasar) + Postgres interno num container só.

# Stage 1: front estático (base /sensornest/)
FROM oven/bun:1-alpine AS web-builder
WORKDIR /app/web
COPY web/package.json web/bun.lock ./
RUN bun install --frozen-lockfile
COPY web ./
ARG VITE_API_URL
ENV VITE_API_URL=${VITE_API_URL}
RUN bun run build

# Stage 2: API
FROM oven/bun:1-alpine AS api-builder
WORKDIR /app/api
COPY api/package.json api/bun.lock ./
RUN bun install --frozen-lockfile
COPY api ./
RUN bun run build

# Stage 3: runner
FROM oven/bun:1-alpine AS runner
WORKDIR /app

RUN apk add --no-cache postgresql17 postgresql17-client tini

ENV NODE_ENV=production

# node_modules completo: o prisma CLI roda o migrate deploy no boot
COPY --from=api-builder /app/api/node_modules ./api/node_modules
COPY --from=api-builder /app/api/dist ./api/dist
COPY --from=api-builder /app/api/package.json /app/api/prisma.config.ts ./api/
COPY --from=api-builder /app/api/prisma ./api/prisma
COPY --from=web-builder /app/web/dist ./web

COPY docker/serve-web.ts ./serve-web.ts
COPY docker/docker-entrypoint.sh ./docker-entrypoint.sh
RUN chmod +x docker-entrypoint.sh

EXPOSE 7772 7773
ENTRYPOINT ["/sbin/tini", "--"]
CMD ["./docker-entrypoint.sh"]
