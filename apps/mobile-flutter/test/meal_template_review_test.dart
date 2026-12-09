import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formivaro/src/nutrition_api.dart';
import 'package:formivaro/src/meal_template_review.dart';

void main() {
  final items = [
    MealTemplateItem.fromJson({
      'foodId': 'food-1',
      'foodName': 'Dal',
      'grams': 150,
    }),
    MealTemplateItem.fromJson({
      'foodId': 'food-2',
      'foodName': 'Rice',
      'grams': 100,
    }),
  ];
  test(
    'batch uses fresh distinct IDs, exact edited portions and selected meal',
    () {
      var id = 0;
      final rows = templateLogRows(
        items,
        [175.125, 50],
        '2026-12-09',
        'DINNER',
        makeId: () => 'id-${++id}',
      );
      expect(rows[0]['id'], 'id-1');
      expect(rows[1]['id'], 'id-2');
      expect(rows[0]['entry'], {
        'foodId': 'food-1',
        'date': '2026-12-09',
        'meal': 'DINNER',
        'grams': 175.125,
        'expectedVersion': null,
      });
      expect(items[0].grams, 150);
      expect(
        () => templateLogRows(items, [1, 0], '2026-12-09', 'DINNER'),
        throwsArgumentError,
      );
      expect(
        () => templateLogRows(items, [1, 2], '2026-12-09', 'UNKNOWN'),
        throwsArgumentError,
      );
    },
  );
  testWidgets(
    'review validates portions and returns edited grams without mutating template',
    (tester) async {
      TemplateReview? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) => Scaffold(
              body: TextButton(
                onPressed: () async {
                  result = await showDialog<TemplateReview>(
                    context: c,
                    builder: (_) => TemplateReviewDialog(
                      items: items,
                      date: '2026-12-09',
                      initialMeal: 'LUNCH',
                      initialName: 'Dal rice',
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Dinner'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('template-grams-0')),
        '0',
      );
      await tester.tap(find.text('Log meal'));
      await tester.pumpAndSettle();
      expect(find.text('Enter 0.001–5000 g, max 3 decimals'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('template-grams-0')),
        '175.125',
      );
      await tester.tap(find.text('Log meal'));
      await tester.pumpAndSettle();
      expect(result?.meal, 'DINNER');
      expect(result?.grams, [175.125, 100]);
      expect(items[0].grams, 150);
    },
  );
}
