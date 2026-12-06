#!/usr/bin/env bash
set -euo pipefail
curl --fail --silent --show-error http://127.0.0.1:8080/api/v1/status; echo
curl --fail --silent --show-error http://127.0.0.1:8080/actuator/health; echo
curl --fail --silent --show-error http://127.0.0.1:8081/realms/formivaro/.well-known/openid-configuration > /dev/null; echo 'Keycloak discovery OK'
curl --fail --silent --show-error http://127.0.0.1:8000/health; echo
