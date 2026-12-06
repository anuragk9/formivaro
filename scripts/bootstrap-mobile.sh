#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../apps/mobile-flutter"
if [[ ! -d ios && ! -d android ]]; then
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  flutter create --no-pub --platforms=android,ios --org com.formivaro --project-name formivaro "$tmp/formivaro"
  cp -R "$tmp/formivaro/ios" "$tmp/formivaro/android" .
  cp "$tmp/formivaro/.metadata" .
  # Android cleartext is explicitly restricted to debug builds.
  python3 - <<'PY2'
from pathlib import Path
p=Path('android/app/src/debug/AndroidManifest.xml')
s=p.read_text().replace('</manifest>', '    <application android:usesCleartextTraffic="true" />\n</manifest>')
p.write_text(s)
PY2
elif [[ ! -d ios || ! -d android ]]; then
  echo 'Partial platform generation detected; inspect before retrying.' >&2; exit 1
fi
flutter pub get
