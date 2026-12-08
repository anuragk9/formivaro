#!/usr/bin/env python3
"""Add a narrowly scoped route to Phase 1D; fail without writing on mismatched source."""
from pathlib import Path
import re
import sys

root = Path(__file__).resolve().parent.parent
path = root / 'apps/mobile-flutter/lib/src/account_screen.dart'
original = path.read_text()
marker = '// Phase 2A.2 nutrition route'
if marker in original:
    print('Nutrition route already installed. No changes made.')
    sys.exit(0)
if 'nutrition_screen.dart' in original:
    sys.exit('Existing nutrition import detected. Review manually; no changes made.')
text = original

def replace(pattern, replacement):
    global text
    text, n = re.subn(pattern, lambda m: replacement(m), text, flags=re.M)
    if n != 1:
        sys.exit(f'Expected one matching anchor, got {n}: {pattern}. No changes made.')

replace(r"^import 'account_session\.dart';$", lambda m: m[0]+"\nimport 'nutrition_screen.dart';")
replace(r'^\s*bool remember = false;', lambda m: '\n  String? nutritionTimeZone;\n'+m[0].lstrip('\n'))
replace(r'void resetPreferences\(\)\s*\{', lambda m:m[0]+'\n    nutritionTimeZone = null;')
replace(r"verified\s*=\s*profile\['adultVerified'\]\s*==\s*true;", lambda m:m[0]+"\n    nutritionTimeZone = profile['timeZone'] as String?;")
replace(r'  Future<void> save\(\) async \{', lambda m:'''  // Phase 2A.2 nutrition route
  Future<void> openNutrition() async {
    final zone = nutritionTimeZone;
    if (busy || !loaded || !verified || zone == null) return;
    final ended = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => NutritionScreen(session: session, timeZone: zone),
    ));
    if (!mounted) return;
    if (ended == true) {
      setState(() { busy = true; message = 'Session ended. Sign in again.'; });
      await clearAfterFailure();
      if (mounted) setState(() => busy = false);
    }
  }

'''+m[0])
replace(r'\]\s*else\s*\.\.\.\[', lambda m:m[0]+'''
        FilledButton.icon(
          onPressed: busy || !verified || nutritionTimeZone == null ? null : openNutrition,
          icon: const Icon(Icons.restaurant_outlined),
          label: const Text('Open nutrition diary'),
        ),
        if (!verified)
          const Notice('Nutrition diary requires verified adult eligibility. Self-attestation does not unlock it.'),
''')
replace(r'Basic preferences only\. The adult eligibility gate and actual fitness records are not enabled\.', lambda _: 'Nutrition is available only for verified adult accounts. Other fitness features remain in preview.')
if '--check' in sys.argv:
    print('All account-screen anchors matched. No changes made.')
else:
    path.write_text(text)
    print(f'Updated {path.relative_to(root)}. Review git diff before committing.')
