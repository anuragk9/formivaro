# Phase 1B — User-first mobile UI preview

This increment follows User_First_Scope_v1.1.md (separate scope amendment). It changes Flutter source and widget tests only, and adds this guide. It intentionally does not modify Spring Boot, Keycloak, native platform directories, pubspec, CI or other Phase 1A files. Apply on a clean branch after preserving Phase 1A changes. No new dependencies: SDK Material 3, ChangeNotifier/ListenableBuilder, IndexedStack and existing HTTP client. Riverpod/GoRouter and native OIDC integration remain future architecture decisions; this avoids changing dependency resolution before the UI is verified.

## Working in this preview
- Welcome screen with reduced-motion-aware entrance animation, adult self-attestation for the preview, goal/experience/equipment/day/duration selectors.
- Light, dark and system themes; five navigation tabs; responsive dashboard, empty states and explicit preview markings.
- Manual sample meals with validation, removal and recalculated totals; water logging; editable preferred weekly days; session summary; reset. In-memory only; no fake health measurements, no history or account persistence.
- Profile developer status endpoint preserves the starter connectivity check. No network call except explicit status check.
- Login/registration, camera, image recognition, workout generation and health sync are clearly marked not connected. No real credentials, health permissions, vendor calls, advertisements, subscriptions or gyms.

## Verify locally
From repository root, run `bash scripts/bootstrap-mobile.sh` if native folders are absent. Then:

```sh
cd apps/mobile-flutter
flutter pub get
dart format lib test
flutter analyze
flutter test
flutter devices
flutter run -d <iOS-device-id> --dart-define=API_BASE_URL=http://127.0.0.1:8082
```

For Android emulator use `--dart-define=API_BASE_URL=http://10.0.2.2:8082`. Test small screens, large text, both themes, empty diary, meal addition/removal, hydration and reset. Backend status optional; start Spring Boot locally to test it. No claim of production readiness or device frame-rate validation. Flutter/Dart SDK not available in packaging environment; run formatter/analyzer/tests on your Mac before merging.

Next: complete mobile OIDC (native callback setup, secure token storage, server-side adult eligibility, profile persistence and logout); replace sample data with user-scoped APIs; implement manual nutrition, then provider evaluation, exercise catalogue and validated planning. Do not launch this preview as a fitness product.
