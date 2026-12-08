#!/usr/bin/env python3
"""Integrate Phase 2A.3 with existing Phase 2A.2 source; check all anchors before writing."""
from pathlib import Path
import argparse
import difflib
import re
import sys

parser = argparse.ArgumentParser()
parser.add_argument('--check', action='store_true')
args = parser.parse_args()
root = Path(__file__).resolve().parents[1]
base = root / 'apps/mobile-flutter'
paths = [base/'lib/main.dart', base/'lib/src/account_screen.dart', base/'test/widget_test.dart']
old = {p:p.read_text() for p in paths}
main, account, test = (old[p] for p in paths)
marker = '// Phase 2A.3 authenticated root'
if marker in main and marker in account:
    print('Authenticated home already integrated. No changes made.')
    sys.exit(0)
if marker in main or marker in account:
    sys.exit('Partial integration detected. Review local changes; no files changed.')

def sub(s, pattern, replacement):
    out, n = re.subn(pattern, lambda m: replacement(m) if callable(replacement) else replacement, s, flags=re.M)
    if n != 1:
        sys.exit(f'Expected one anchor, found {n}: {pattern}. No files changed.')
    return out

main = sub(main, r"^import 'src/screens\.dart';$", lambda m:m[0]+"\nimport 'src/account_screen.dart';")
main = sub(main, r'const FormivaroApp\(\{super\.key\}\);', '''const FormivaroApp({super.key, this.previewOnly = false});
  final bool previewOnly;''')
main = sub(main, r'home:\s*PreviewRoot\(state:\s*state,?\),', '''// Phase 2A.3 authenticated root
      home: widget.previewOnly
          ? PreviewRoot(state: state)
          : AccountScreen(onThemeChanged: state.setTheme),''')
account = sub(account, r"^import 'nutrition_screen\.dart';$", lambda m:m[0]+"\nimport 'authenticated_home.dart';")
account = sub(account, r'const AccountScreen\(\{super\.key\}\);', '''const AccountScreen({super.key, this.onThemeChanged});
  final ValueChanged<ThemeMode>? onThemeChanged;''')
account = sub(account, r'String\? nutritionTimeZone;', '''// Phase 2A.3 authenticated root
  String? nutritionTimeZone;
  bool savedPreferences = false, showHome = false;
  bool get homeAllowed => canEnterFitnessHome(loaded: loaded, verified: verified,
      saved: savedPreferences, attested: attested, timeZone: nutritionTimeZone);''')
account = sub(account, r'nutritionTimeZone = null;', '''nutritionTimeZone = null;
    savedPreferences = false; showHome = false;''')
account = sub(account, r"loaded = true;\s*message = preferences\.statusCode", '''loaded = true;
    savedPreferences = preferences.statusCode == 200;
    showHome = homeAllowed;
    message = preferences.statusCode''')
account = sub(account, r"message = 'Preferences saved to your account\.';", '''savedPreferences = true;
      showHome = homeAllowed;
      message = showHome ? 'Preferences saved to your account.' : 'Preferences saved. Adult verification must be completed before fitness access.';
      if (mounted && showHome) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('You’re all set! Preferences saved.')));
      }''')
account = sub(account, r'  Future<void> signOut\(\{bool browser = true\}\) async \{', '''  Future<void> accessLost(String reason) async {
    if (!mounted) return;
    setState(() { busy = true; message = reason; resetPreferences(); });
    await clearAfterFailure();
    if (mounted) setState(() => busy = false);
  }

  Future<void> cancelEdit() async {
    if (busy) return;
    setState(() { busy = true; message = ''; });
    try { await loadAccount(); }
    on AccountFailure catch (e) { message = e.message; await clearAfterFailure(); }
    catch (_) { message = 'Could not reload preferences. Sign in again.'; await clearAfterFailure(); }
    finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> signOut({bool browser = true}) async {''')
# Keep the account screen as owner of the session and HTTP client, rather than
# opening a new account route on every tab or handing tokens to another account.
account = sub(account, r'Widget build\(BuildContext context\)\s*=>\s*PopScope\(', '''Widget build(BuildContext context) {
    if (showHome && homeAllowed) {
      return AuthenticatedHome(session: session, timeZone: nutritionTimeZone!,
        goal: goal, equipment: equipment, days: Set<int>.unmodifiable(days), duration: duration,
        openNutrition: openNutrition, editPreferences: () => setState(() => showHome = false),
        signOut: () => signOut(), accessLost: accessLost, onThemeChanged: widget.onThemeChanged);
    }
    return PopScope(''')
account = sub(account, r"appBar:\s*AppBar\(title:\s*const Text\('Account sign-in'\),?\),", "appBar: AppBar(title: Text(loaded ? 'Fitness preferences' : 'Account sign-in')),")
account = sub(account, r"const SectionTitle\(\s*'Your fitness space',\s*subtitle:\s*'Your preferences follow your account\.',?\s*\),", '''SectionTitle(loaded ? 'Make it yours' : 'Welcome to Formivaro',
        subtitle: loaded ? 'Choose your fitness preferences.' : 'Your fitness. Your journey. No ads or subscriptions.'),''')
account = sub(account, r"const Notice\(\s*'Nutrition is available only for verified adult accounts\. Other fitness features remain in preview\.'\s*,?\s*\),?", "const Notice('Fitness access requires verified adult eligibility. Workout generation is not connected yet.'),")
# Keep existing adult gate and direct diary route; onboarding cannot bypass verification.
account = sub(account, r'onPressed:\s*busy\s*\|\|\s*!verified\s*\|\|\s*nutritionTimeZone\s*==\s*null\s*\?\s*null\s*:\s*openNutrition,', 'onPressed: busy || !homeAllowed ? null : openNutrition,')
account = sub(account, r"if \(!verified\)\s*const Notice\(\s*'Nutrition diary requires verified adult eligibility\. Self-attestation does not unlock it\.'\s*,?\s*\),", '''if (!verified) const Notice('Nutrition diary requires verified adult eligibility. Self-attestation does not unlock it.'),
        if (savedPreferences && verified) TextButton(onPressed: busy ? null : cancelEdit, child: const Text('Return to dashboard without changes')),''')
account = sub(account, r"const Notice\(\s*'The fitness dashboard remains an independent sample-data preview\. No ads or subscriptions\.'\s*,?\s*\),", "const Notice('Your account is private. No ads or subscriptions.'),")
account = sub(account, r'(?m)^}\s*\nclass _AccountHttpFailure', '  }\n}\nclass _AccountHttpFailure')
# Existing widget tests intentionally exercise the old preview; leave their assertions intact.
if 'const FormivaroApp()' not in test:
    sys.exit('Preview test entry point changed; no files changed.')
test = test.replace('const FormivaroApp()', 'const FormivaroApp(previewOnly: true)')
new = dict(zip(paths, (main, account, test)))
for p in paths:
    print(''.join(difflib.unified_diff(old[p].splitlines(True), new[p].splitlines(True), fromfile=str(p.relative_to(root)), tofile=str(p.relative_to(root)))), end='')
if args.check:
    print('\nAll integration anchors matched. No changes made.')
else:
    for p, s in new.items(): p.write_text(s)
    print('\nAuthenticated home integrated. Review git diff before committing.')
