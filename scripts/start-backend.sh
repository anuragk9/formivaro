#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ -f .env ]] || { echo 'Run scripts/init-local.sh first'; exit 1; }
set -a
source .env
set +a
if [[ $(uname -s) == Darwin ]]; then
  export JAVA_HOME=$(/usr/libexec/java_home -v 21)
  export PATH="$JAVA_HOME/bin:$PATH"
fi
cd services/backend-spring-boot
exec mvn spring-boot:run
