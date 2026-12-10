#!/usr/bin/env bash
# Closed staging only. DUMP FILES CONTAIN PRIVATE DATA; use encrypted volume.
set -euo pipefail
umask 077
if [[ $# -ne 2 ]]; then echo 'Usage: backup.sh /absolute/staging.env /absolute/encrypted/backup-dir' >&2; exit 2; fi
here=$(cd -- "$(dirname -- "$0")" && pwd)
env_file=$1; dest=$2
[[ "$env_file" = /* && "$dest" = /* && -f "$env_file" && -d "$dest" ]]
folder=$(mktemp -d "$dest/formivaro-$(date -u +%Y%m%dT%H%M%SZ)-XXXXXX")
compose=(docker compose --env-file "$env_file" -f "$here/compose.yml")
"${compose[@]}" exec -T app-db pg_dump -U formivaro -Fc formivaro > "$folder/app.dump.part"
"${compose[@]}" exec -T identity-db pg_dump -U keycloak -Fc keycloak > "$folder/identity.dump.part"
test -s "$folder/app.dump.part"; test -s "$folder/identity.dump.part"
mv "$folder/app.dump.part" "$folder/app.dump"; mv "$folder/identity.dump.part" "$folder/identity.dump"
echo "Backups written to $folder. Validate with pg_restore --list and test restoration separately."
