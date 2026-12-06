#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ! -f .env ]]; then
  umask 077
  printf 'POSTGRES_PASSWORD=%s\nKEYCLOAK_ADMIN_PASSWORD=%s\n' "$(openssl rand -hex 24)" "$(openssl rand -hex 24)" > .env
fi
if grep -q REPLACE_ME .env; then echo 'Replace placeholder passwords in .env first.' >&2; exit 1; fi
printf 'Local .env ready. Keep it private.\n'
