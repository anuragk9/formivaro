import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:formivaro/src/nutrition_api.dart';
import 'package:formivaro/src/workout_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('workout retries preserve payload and ID', () async {
    final bodies = <String>[];
    final paths = <String>[];
    final client = MockClient((r) async {
      expect(r.headers['authorization'], 'Bearer test');
      bodies.add(r.body);
      paths.add(r.url.path);
      return http.Response(
        bodies.length == 1 ? '' : jsonEncode({'id': 'set-id'}),
        bodies.length == 1 ? 503 : 200,
      );
    });
    addTearDown(client.close);
    final api = WorkoutApi(
      NutritionApi(
        client: client,
        token: () async => 'test',
        checkEndpoints: () {},
      ),
    );
    final data = <String, Object>{
      'exerciseId': 'chair-squat',
      'date': '2026-12-08',
      'reps': 8,
      'weightKg': 0,
    };
    await expectLater(
      api.save('set-id', data),
      throwsA(isA<NutritionFailure>()),
    );
    expect((await api.save('set-id', data))['id'], 'set-id');
    expect(bodies[0], bodies[1]);
    expect(paths.toSet(), {'/api/v1/me/workout/sets/set-id'});
  });
  test('history handles forbidden access', () async {
    final client = MockClient((r) async {
      expect(r.url.queryParameters['days'], '30');
      return http.Response('', 403);
    });
    addTearDown(client.close);
    final api = WorkoutApi(
      NutritionApi(
        client: client,
        token: () async => 'test',
        checkEndpoints: () {},
      ),
    );
    await expectLater(
      api.history(days: 30),
      throwsA(
        isA<NutritionFailure>().having((e) => e.blocked, 'blocked', true),
      ),
    );
  });
}
