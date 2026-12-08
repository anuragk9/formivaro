import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:formivaro/src/nutrition_api.dart';

const foodId = '11111111-1111-4111-8111-111111111111';
const entryId = '22222222-2222-4222-8222-222222222222';
const day = '2026-12-08';
const food = {
  'id': foodId,
  'name': 'Synthetic food',
  'kcalPer100g': 200,
  'proteinPer100g': 10,
  'carbsPer100g': 30,
  'fatPer100g': 4,
  'source': 'USER_PROVIDED',
};
const nutrients = {'kcal': 300, 'protein': 15, 'carbs': 45, 'fat': 6};
const entry = {
  'id': entryId,
  'foodId': foodId,
  'foodName': 'Synthetic food',
  'date': day,
  'meal': 'LUNCH',
  'grams': 150,
  'version': 0,
  'nutrients': nutrients,
};
http.Response jsonResponse(Object data) => http.Response(
  jsonEncode(data),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
NutritionApi api(MockClient client) => NutritionApi(
  client: client,
  token: () async => 'test-token',
  checkEndpoints: () {},
  base: 'http://127.0.0.1:8082',
);

void main() {
  test('reads authoritative totals and preserves entry version', () async {
    final client = MockClient((r) async {
      expect(r.method, 'GET');
      expect(r.url.path, '/api/v1/me/nutrition/days/$day');
      expect(r.url.port, 8082);
      expect(r.headers['authorization'], 'Bearer test-token');
      expect(r.followRedirects, isFalse);
      return jsonResponse({
        'date': day,
        'entries': [entry],
        'totals': nutrients,
      });
    });
    addTearDown(client.close);
    final result = await api(client).day(day);
    expect(result.totals.kcal, 300);
    expect(result.entries.single.version, 0);
    expect(result.entries.single.foodId, foodId);
  });
  test('search encodes text and pagination', () async {
    final client = MockClient((r) async {
      expect(r.url.queryParameters, {
        'q': 'rice & dal',
        'offset': '30',
        'limit': '30',
      });
      return jsonResponse([food]);
    });
    addTearDown(client.close);
    expect(
      (await api(
        client,
      ).search('rice & dal', offset: 30)).single.per100g.protein,
      10,
    );
  });
  test('creates immutable personal food with explicit label fields', () async {
    final data = <String, Object?>{
      'name': 'Synthetic food',
      'kcalPer100g': 200,
      'proteinPer100g': 10,
      'carbsPer100g': 30,
      'fatPer100g': 4,
    };
    final client = MockClient((r) async {
      expect(r.method, 'PUT');
      expect(r.url.path.endsWith('/foods/$foodId'), isTrue);
      expect(jsonDecode(r.body), data);
      return jsonResponse(food);
    });
    addTearDown(client.close);
    expect((await api(client).createFood(foodId, data)).id, foodId);
  });
  test(
    'retry sends identical UUID and payload; no client calories or user ID',
    () async {
      final data = <String, Object?>{
        'foodId': foodId,
        'date': day,
        'meal': 'LUNCH',
        'grams': 150,
        'expectedVersion': null,
      };
      var attempts = 0;
      final client = MockClient((r) async {
        expect(r.url.path.endsWith('/entries/$entryId'), isTrue);
        expect(jsonDecode(r.body), data);
        return ++attempts == 1 ? http.Response('', 503) : jsonResponse(entry);
      });
      addTearDown(client.close);
      final a = api(client);
      await expectLater(
        a.saveEntry(entryId, data),
        throwsA(
          isA<NutritionFailure>().having((e) => e.uncertain, 'uncertain', true),
        ),
      );
      expect((await a.saveEntry(entryId, data)).grams, 150);
      expect(attempts, 2);
    },
  );
  test('edit and delete include optimistic version', () async {
    final client = MockClient((r) async {
      if (r.method == 'DELETE') {
        expect(r.url.queryParameters['expectedVersion'], '7');
        return http.Response('', 204);
      }
      expect(jsonDecode(r.body)['expectedVersion'], 6);
      return jsonResponse({...entry, 'version': 7});
    });
    addTearDown(client.close);
    final a = api(client);
    expect(
      (await a.saveEntry(entryId, {
        'foodId': foodId,
        'date': day,
        'meal': 'LUNCH',
        'grams': 150,
        'expectedVersion': 6,
      })).version,
      7,
    );
    await a.deleteEntry(entryId, 7);
  });
  test('403 blocks access; 409 is a definite conflict', () async {
    for (final code in [403, 409]) {
      final client = MockClient((_) async => http.Response('', code));
      addTearDown(client.close);
      await expectLater(
        api(client).day(day),
        throwsA(
          isA<NutritionFailure>()
              .having((e) => e.status, 'status', code)
              .having((e) => e.blocked, 'blocked', code == 403)
              .having((e) => e.uncertain, 'uncertain', false),
        ),
      );
    }
  });
  test('calendar uses account time zone and matches leap-year window', () {
    final instant = DateTime.utc(2026, 12, 7, 20);
    expect(diaryDate(accountToday('Asia/Kolkata', now: instant)), '2026-12-08');
    expect(diaryDate(accountToday('UTC', now: instant)), '2026-12-07');
    expect(
      diaryDate(earliestDiaryDate(DateTime.utc(2024, 2, 29))),
      '2023-03-01',
    );
  });
  test('numeric input and client UUID validation', () {
    expect(nutritionNumber('12.345', max: 100), 12.345);
    for (final invalid in [
      'NaN',
      'Infinity',
      '1e2',
      '-1',
      '1.0001',
      '101',
      '',
    ]) {
      expect(nutritionNumber(invalid, max: 100), isNull);
    }
    expect(nutritionNumber('0', max: 5000, positive: true), isNull);
    final id = newNutritionId();
    expect(
      id,
      matches(
        RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
        ),
      ),
    );
    expect(newNutritionId(), isNot(id));
  });
}
