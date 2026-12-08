import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:formivaro/src/nutrition_api.dart';
import 'package:formivaro/src/wellness_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'missing values remain unknown; save uses absolute values and version',
    () async {
      final client = MockClient((request) async {
        expect(request.headers['authorization'], 'Bearer test');
        if (request.method == 'GET') {
          expect(request.url.path, '/api/v1/me/wellness/history');
          expect(request.url.queryParameters['days'], '30');
          return http.Response(
            '{"from":"2026-11-09","to":"2026-12-08","days":[]}',
            200,
          );
        }
        expect(request.method, 'PUT');
        expect(request.url.path, '/api/v1/me/wellness/days/2026-12-08');
        expect(jsonDecode(request.body), {
          'waterMl': 250,
          'weightKg': null,
          'expectedVersion': -1,
        });
        return http.Response(
          '{"date":"2026-12-08","waterMl":250,"weightKg":null,"version":0}',
          200,
        );
      });
      addTearDown(client.close);
      final api = WellnessApi(
        NutritionApi(
          client: client,
          token: () async => 'test',
          checkEndpoints: () {},
        ),
      );
      expect((await api.history(30)).day('2026-12-08'), isNull);
      final day = await api.save(
        const WellnessDay('2026-12-08', 250, null, -1),
      );
      expect(day.waterMl, 250);
      expect(day.weightKg, isNull);
      expect(day.version, 0);
    },
  );
  test('conflict and access errors preserve status', () async {
    var status = 409;
    final client = MockClient((_) async => http.Response('', status));
    addTearDown(client.close);
    final api = WellnessApi(
      NutritionApi(
        client: client,
        token: () async => 'test',
        checkEndpoints: () {},
      ),
    );
    await expectLater(
      api.history(7),
      throwsA(isA<NutritionFailure>().having((e) => e.status, 'status', 409)),
    );
    status = 403;
    await expectLater(
      api.history(7),
      throwsA(
        isA<NutritionFailure>().having((e) => e.blocked, 'blocked', true),
      ),
    );
  });
}
