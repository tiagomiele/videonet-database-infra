#!/bin/sh
# Executado pelo entrypoint do PostgreSQL só na primeira subida (volume vazio).
set -eu
psql -v ON_ERROR_STOP=1 \
  --username "$POSTGRES_USER" \
  --dbname "$POSTGRES_DB" \
  -v banco="$POSTGRES_DB" \
  -v auth_senha="$AUTH_DB_PASSWORD" \
  -v video_senha="$VIDEO_DB_PASSWORD" \
  -v processor_senha="$PROCESSOR_DB_PASSWORD" \
  -f /videonet/sql/01-schemas.sql
