import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:formivaro/src/exercise_demo.dart';
import 'package:formivaro/src/exercise_muscles.dart';

void main() {
  test('every exercise has a named muscle map', () {
    expect(animatedExercises.length, 36);
    expect(exerciseTargets.length, 102);
    expect(exerciseTargets.keys.toSet(), containsAll(animatedExercises));
    expect(exerciseTargets['lat-pulldown']!.$1, 'Lats');
    expect(exerciseTargets['leg-extension']!.$1, 'Quads');
  });
  testWidgets('muscle map displays primary and supporting names', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: ExerciseMuscles(id: 'lat-pulldown')),
      ),
    );
    expect(find.text('Primary: Lats'), findsOneWidget);
    expect(find.text('Supporting: Biceps, Upper back'), findsOneWidget);
    expect(find.text('Front'), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
  });
  for (final id in gymAnimatedExercises) {
    testWidgets('$id renders and plays', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExerciseDemo(id: id, name: id, instructions: 'Test'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Play demonstration'));
      await tester.tap(find.text('Play demonstration'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 750));
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('Pause demonstration'));
      await tester.tap(find.text('Pause demonstration'));
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
