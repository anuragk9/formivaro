import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:formivaro/src/nutrition_api.dart';
import 'package:formivaro/src/exercise_demo.dart';

void main() {
  NutritionApi api(http.Client client) => NutritionApi(
    client: client,
    token: () async => 'test',
    checkEndpoints: () {},
  );
  test('favourite toggles use idempotent PUT and DELETE', () async {
    final calls = <String>[];
    final client = MockClient((r) async {
      calls.add('${r.method} ${r.url.pathSegments.last}');
      expect(r.headers['authorization'], 'Bearer test');
      return r.method == 'GET'
          ? http.Response('["test-id"]', 200)
          : http.Response('', 204);
    });
    addTearDown(client.close);
    final a = api(client);
    expect(await a.favorites(), {'test-id'});
    await a.setFavorite('test-id', true);
    await a.setFavorite('test-id', false);
    expect(calls, ['GET favorites', 'PUT test-id', 'DELETE test-id']);
  });
  test('versioned goal update and clearing', () async {
    final client = MockClient((r) async {
      if (r.method == 'PUT') {
        expect(jsonDecode(r.body), {'kcal': 2000, 'expectedVersion': -1});
        return http.Response('{"kcal":2000,"version":0}', 200);
      }
      expect(r.method, 'DELETE');
      expect(r.url.queryParameters['expectedVersion'], '0');
      return http.Response('', 204);
    });
    addTearDown(client.close);
    final a = api(client);
    await a.setGoal(2000, -1);
    await a.setGoal(null, 0);
  });
  test('batch retry retains identical item UUIDs and data', () async {
    final rows = <Map<String, Object?>>[
      {
        'id': 'one',
        'entry': {
          'foodId': 'a',
          'date': '2026-12-08',
          'meal': 'LUNCH',
          'grams': 100,
          'expectedVersion': null,
        },
      },
      {
        'id': 'two',
        'entry': {
          'foodId': 'b',
          'date': '2026-12-08',
          'meal': 'LUNCH',
          'grams': 150,
          'expectedVersion': null,
        },
      },
    ];
    var calls = 0;
    final client = MockClient((r) async {
      expect(r.method, 'POST');
      expect(r.url.path.endsWith('/batch'), isTrue);
      expect(jsonDecode(r.body), rows);
      return ++calls == 1 ? http.Response('', 503) : http.Response('[]', 200);
    });
    addTearDown(client.close);
    final a = api(client);
    await expectLater(a.batch(rows), throwsA(isA<NutritionFailure>()));
    await a.batch(rows);
    expect(calls, 2);
  });
  test('schematic demonstrations cover all 16 Release 5 exercise IDs', () {
    expect(
      animatedExercises,
      containsAll({
        'chair-squat',
        'wall-pushup',
        'bridge',
        'bird-dog',
        'calf-raise',
        'prone-w',
        'dumbbell-row',
        'goblet-squat',
        'dumbbell-press',
        'dumbbell-curl',
        'heel-slide',
        'shoulder-roll',
        'seated-knee-extension',
        'wall-slide',
        'standing-march',
        'seated-ankle-pump',
      }),
    );
  });
}
