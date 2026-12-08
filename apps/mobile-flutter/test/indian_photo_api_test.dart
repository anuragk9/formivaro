import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:formivaro/src/nutrition_api.dart';

NutritionApi makeApi(http.Client client) => NutritionApi(
  client: client,
  token: () async => 'test-token',
  checkEndpoints: () {},
  base: 'http://127.0.0.1:8082',
);
void main() {
  test('Indian catalogue uses backend, source ID and explicit page', () async {
    final client = MockClient((r) async {
      expect(r.url.path, '/api/v1/me/nutrition/indian');
      expect(r.url.queryParameters, {'q': 'dal', 'page': '2'});
      return http.Response(
        jsonEncode({
          'foods': [
            {
              'id': '2026.11.17:dal:home',
              'name': 'Dal (home)',
              'serving': 'Synthetic serving',
              'servingGrams': 150,
              'kcalPer100g': 100,
            },
          ],
          'hasMore': false,
        }),
        200,
      );
    });
    addTearDown(client.close);
    final page = await makeApi(client).searchIndian('dal', page: 2);
    expect(page.foods.single.servingGrams, 150);
  });
  test(
    'photo suggestions return no authoritative nutrition label and preserve unknown grams',
    () async {
      final client = MockClient((r) async {
        expect(r.method, 'POST');
        expect(r.url.path, '/api/v1/me/nutrition/photo-suggestions');
        expect(r.headers['authorization'], 'Bearer test-token');
        expect(r.headers['content-type'], contains('multipart/form-data'));
        expect(r.body, contains('consent'));
        return http.Response(
          jsonEncode({
            'items': [
              {'name': 'Dal', 'estimatedGrams': null},
            ],
          }),
          200,
        );
      });
      addTearDown(client.close);
      final items = await makeApi(client).scanPhoto([1, 2, 3]);
      expect(items.single.name, 'Dal');
      expect(items.single.grams, isNull);
    },
  );
}
