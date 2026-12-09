import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:formivaro/src/account_session.dart';
import 'package:formivaro/src/exercise_demo.dart';
import 'package:formivaro/src/nutrition_api.dart';
import 'package:formivaro/src/nutrition_screen.dart';

void main() {
  testWidgets(
    'external stars import once, persist on reopening, and unstar without logging',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      const indianId = '2026.11.17:synthetic:home';
      const personalIndian = '11111111-1111-4111-8111-111111111111';
      const personalUsda = '22222222-2222-4222-8222-222222222222';
      final stars = <String>{};
      var indianImports = 0, usdaImports = 0, diaryWrites = 0;
      Map<String, Object> food(String id, String source) => {
        'id': id,
        'name': 'Synthetic food',
        'source': source,
        'kcalPer100g': 200,
        'proteinPer100g': 10,
        'carbsPer100g': 30,
        'fatPer100g': 4,
      };
      http.Response json(Object data) => http.Response(jsonEncode(data), 200);
      final client = MockClient((r) async {
        final path = r.url.path;
        if (path.contains('/days/'))
          return json({
            'date': r.url.pathSegments.last,
            'entries': [],
            'totals': {'kcal': 0, 'protein': 0, 'carbs': 0, 'fat': 0},
          });
        if (path.endsWith('/favorite-sources'))
          return json([
            if (stars.contains(personalIndian))
              {'foodId': personalIndian, 'indianId': indianId, 'fdcId': null},
            if (stars.contains(personalUsda))
              {'foodId': personalUsda, 'indianId': null, 'fdcId': 123456},
          ]);
        if (path.endsWith('/favorites')) return json(stars.toList());
        if (path.endsWith('/foods')) return json([]);
        if (path.endsWith('/indian'))
          return json({
            'foods': [
              {
                'id': indianId,
                'name': 'Synthetic dal',
                'serving': '1 bowl',
                'servingGrams': 150,
                'kcalPer100g': 200,
              },
            ],
            'hasMore': false,
          });
        if (path.endsWith('/catalog'))
          return json({
            'foods': [
              {
                'fdcId': 123456,
                'name': 'Synthetic rice',
                'dataType': 'SR Legacy',
              },
            ],
            'hasMore': false,
          });
        if (r.method == 'PUT' && path.contains('/indian/')) {
          indianImports++;
          return json(food(personalIndian, 'KATORI_INDIAN'));
        }
        if (r.method == 'PUT' && path.contains('/catalog/')) {
          usdaImports++;
          return json(food(personalUsda, 'USDA_FDC'));
        }
        if (path.contains('/favorites/')) {
          if (r.method == 'PUT') {
            stars.add(r.url.pathSegments.last);
          } else if (r.method == 'DELETE') {
            stars.remove(r.url.pathSegments.last);
          } else {
            fail('Unexpected favourite method');
          }
          return http.Response('', 204);
        }
        if (path.contains('/entries/') || path.endsWith('/batch')) {
          diaryWrites++;
        }
        fail('Unexpected request: ${r.method} $path');
      });
      addTearDown(client.close);
      final api = NutritionApi(
        client: client,
        token: () async => 'test',
        checkEndpoints: () {},
      );
      await tester.pumpWidget(
        MaterialApp(
          home: NutritionScreen(
            session: AccountSession(),
            timeZone: 'UTC',
            apiOverride: api,
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> openPicker() async {
        final add = find.byTooltip('Add food to Breakfast');
        await tester.ensureVisible(add);
        await tester.tap(add);
        await tester.pumpAndSettle();
      }

      Future<void> tapText(String text) async {
        await tester.tap(find.text(text));
        await tester.pumpAndSettle();
      }

      Future<void> tapStar(String tooltip) async {
        await tester.tap(find.byTooltip(tooltip));
        await tester.pumpAndSettle();
      }

      await openPicker();
      await tapText('Indian foods');
      await tapStar('Add favourite');
      expect(stars, {personalIndian});
      expect(indianImports, 1);
      expect(find.text('Choose food'), findsOneWidget);
      await tapText('USDA');
      await tester.enterText(find.byType(TextField), 'rice');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tapStar('Add favourite');
      expect(stars, {personalIndian, personalUsda});
      expect(usdaImports, 1);
      await tapText('Cancel');
      await openPicker();
      await tapText('Indian foods');
      expect(find.byTooltip('Remove favourite'), findsOneWidget);
      await tapStar('Remove favourite');
      expect(stars, {personalUsda});
      expect(indianImports, 1);
      await tapText('USDA');
      await tester.enterText(find.byType(TextField), 'rice');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
      await tapStar('Remove favourite');
      expect(stars, isEmpty);
      expect(usdaImports, 1);
      expect(diaryWrites, 0);
      await tapText('Cancel');
    },
  );
  for (final id in animatedExercises) {
    testWidgets('$id demonstration renders and can play/pause', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ExerciseDemo(
              id: id,
              name: id,
              instructions: 'Synthetic test instructions',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Play demonstration'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Pause demonstration'));
      await tester.pumpAndSettle();
      expect(find.text('Play demonstration'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
