import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:formivaro/src/nutrition_api.dart';
import 'package:formivaro/src/privacy_screen.dart';

void main() {
  test('meal templates reuse IDs and send exact grams', () async {
    final calls = <http.Request>[];
    final api = NutritionApi(
      client: MockClient((req) async {
        calls.add(req);
        return http.Response(
          req.method == 'DELETE' ? '' : '[]',
          req.method == 'DELETE' ? 204 : 200,
        );
      }),
      token: () async => 'token',
      checkEndpoints: () {},
    );
    final items = <Map<String, Object?>>[
      {'foodId': 'food-id', 'grams': 150.25},
    ];
    await api.saveTemplate('template-id', 'Dal rice', items);
    await api.saveTemplate('template-id', 'Dal rice', items);
    expect(calls[0].body, calls[1].body);
    expect(calls[0].url.path, '/api/v1/me/nutrition/templates/template-id');
    expect(jsonDecode(calls[0].body)['items'][0]['grams'], 150.25);
    expect(await api.templates(), isEmpty);
    await api.deleteTemplate('template-id');
    expect(calls.last.method, 'DELETE');
  });
  test(
    'privacy export and explicit deletion use bearer authentication',
    () async {
      final api = PrivacyApi(
        MockClient((req) async {
          expect(req.headers['authorization'], 'Bearer token');
          expect(req.followRedirects, isFalse);
          if (req.url.path.endsWith('/export'))
            return http.Response('{"formatVersion":1}', 200);
          if (req.method == 'POST') {
            expect(jsonDecode(req.body), {'confirmation': 'DELETE'});
            return http.Response('{"status":"DELETING"}', 200);
          }
          return http.Response('{"status":"DELETING"}', 200);
        }),
        () async => 'token',
        check: () {},
      );
      expect(jsonDecode(await api.export())['formatVersion'], 1);
      expect(await api.deleteAccount(), 'DELETING');
      expect(await api.deletionStatus(), 'DELETING');
    },
  );
}
