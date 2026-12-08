import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formivaro/main.dart';
import 'package:formivaro/src/preview_state.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

Future<void> enterPreview(WidgetTester tester) async {
  await tester.pumpWidget(const FormivaroApp(previewOnly: true));
  await tester.pumpAndSettle();
  final start = find.text('Explore the preview');
  await tester.scrollUntilVisible(start, 200);
  await tester.tap(start);
  await tester.pumpAndSettle();
  await tester.tap(find.text('I am 18 or older'));
  await tester.pumpAndSettle();
  final open = find.text('Open my dashboard');
  await tester.scrollUntilVisible(open, 250);
  await tester.tap(open);
  await tester.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues(<String, String>{});
  });
  test('sample state totals, eligibility and reset', () {
    final state = PreviewState();
    addTearDown(state.dispose);
    state.start();
    state.finish();
    expect(state.onboardingComplete, false);
    state.setAdult(true);
    state.finish();
    expect(state.onboardingComplete, true);
    state.addMeal('Sample', 200);
    state.addMeal('Another', 125);
    expect(state.calories, 325);
    state.removeMeal(state.meals.first);
    expect(state.calories, 125);
    state.addWater();
    state.removeWater();
    state.removeWater();
    expect(state.waterMl, 0);
    state.reset();
    expect(state.meals, isEmpty);
    expect(state.onboardingComplete, false);
  });

  testWidgets('welcome screen is explicit about preview', (tester) async {
    await tester.pumpWidget(const FormivaroApp(previewOnly: true));
    await tester.pumpAndSettle();
    expect(find.text('Formivaro'), findsOneWidget);
    expect(find.text('A stronger you,\none day at a time.'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Sign in / Create account'), 200);
    await tester.tap(find.text('Sign in / Create account'));
    await tester.pumpAndSettle();
    expect(find.text('Account sign-in'), findsOneWidget);
  });

  testWidgets('onboarding and navigation to nutrition and profile', (
    tester,
  ) async {
    await enterPreview(tester);
    expect(find.text('Small steps. Stronger days.'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.restaurant_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Fuel your day'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.person_outline_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Make Formivaro yours'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('Make Formivaro yours'))).brightness,
      Brightness.dark,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('sample meal can be added and totals update', (tester) async {
    await enterPreview(tester);
    await tester.tap(find.byIcon(Icons.restaurant_outlined));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Add sample meal'));
    await tester.tap(find.text('Add sample meal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'Sample rice');
    await tester.enterText(find.byType(TextFormField).at(1), '200');
    await tester.ensureVisible(find.text('Save sample meal'));
    await tester.tap(find.text('Save sample meal'));
    await tester.pumpAndSettle();
    expect(find.text('200 kcal'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
