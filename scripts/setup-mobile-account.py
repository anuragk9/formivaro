#!/usr/bin/env python3
"""Run after flutter pub add flutter_appauth and native project generation."""
from pathlib import Path
import plistlib, re
root = Path(__file__).resolve().parents[1] / 'apps/mobile-flutter'
source = root/'lib/src/screens.dart'
plist = root/'ios/Runner/Info.plist'
gradle = root/'android/app/build.gradle.kts'
if not all(p.exists() for p in (source, plist, gradle)):
    raise SystemExit('Expected existing Flutter Android/iOS project and Phase 1B screens. No files changed.')
s = source.read_text()
if "import 'account_screen.dart';" not in s:
    pattern = r"\(\)\s*=>\s*showPending\(\s*context,\s*'Account sign-in',\s*'Secure Keycloak sign-in and registration will be connected in the next increment\. This build does not ask for passwords or create accounts\.',?\s*\)"
    s, n = re.subn(pattern, "() => Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => const AccountScreen()))", s)
    if n != 1: raise SystemExit('Welcome callback differs from Phase 1B. No files changed; inspect screens.dart.')
    s = "import 'account_screen.dart';\n" + s
    s = s.replace('Development preview only. Use sample data; nothing is stored after the app closes. For adults only.', 'Dashboard preview uses sample data only. Signed-in preferences are saved separately. For adults only.')
    s = s.replace('No signed-in account. Preview entries are kept in memory and cleared on reset or process restart.', 'Sample dashboard only. Account preferences are saved separately. Preview entries clear on reset or restart.')
else:
    if 'const AccountScreen()' not in s: raise SystemExit('Existing account import but no route; inspect screens.dart.')
p = plistlib.loads(plist.read_bytes())
urls = p.setdefault('CFBundleURLTypes', [])
scheme = 'com.formivaro.formivaro'
if not any(scheme in x.get('CFBundleURLSchemes',[]) for x in urls):
    urls.append({'CFBundleTypeRole':'Editor','CFBundleURLSchemes':[scheme]})
# Only local networking exception, not arbitrary loads. Dart allows HTTP only in debug and on loopback.
p.setdefault('NSAppTransportSecurity',{})['NSAllowsLocalNetworking'] = True
g = gradle.read_text()
if 'appAuthRedirectScheme' not in g:
    g, n = re.subn(r'defaultConfig\s*\{', lambda m: m.group(0)+'\n        manifestPlaceholders["appAuthRedirectScheme"] = "'+scheme+'"',g,count=1)
    if n != 1: raise SystemExit('Cannot locate Android defaultConfig; no files changed.')
source.write_text(s)
plist.write_bytes(plistlib.dumps(p,sort_keys=False))
gradle.write_text(g)
# Network and auth redirects are native-only. The generated debug manifest already allows loopback HTTP.
print('Configured account route and native callback scheme. Review git diff before commit.')
