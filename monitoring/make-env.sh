#!/usr/bin/env bash
# Creates monitoring/.env with random passwords (never commit .env).
cd "$(dirname "$0")"
[ -f .env ] && { echo ".env already exists - leaving it alone"; exit 0; }
r() { openssl rand -hex 12; }
printf "PG_PASS=%s\nONMS_DB_PASS=%s\nSNMP_AUTH=%s\nSNMP_PRIV=%s\n" "$(r)" "$(r)" "$(r)" "$(r)" > .env
chmod 600 .env
echo "Created monitoring/.env"
