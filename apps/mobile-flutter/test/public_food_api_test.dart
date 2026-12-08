import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:formivaro/src/nutrition_api.dart';

NutritionApi makeApi(http.Client c) => NutritionApi(
  client: c,
  token: () async => 'local-token',
  checkEndpoints: () {},
  base: 'http://127.0.0.1:8082',
);
void main() {
  test('public search uses backend and explicit pagination', () async {
    final client = MockClient((r) async {
      expect(r.url.path, '/api/v1/me/nutrition/catalog');
      expect(r.url.queryParameters, {'q': 'rice & dal', 'page': '2'});
      expect(r.headers['authorization'], 'Bearer local-token');
      return http.Response(
        jsonEncode({
          'foods': [
            {'fdcId': 123, 'name': 'Example', 'dataType': 'SR Legacy'},
          ],
          'hasMore': true,
        }),
        200,
      );
    });
    addTearDown(client.close);
    final page = await makeApi(client).searchPublic('rice & dal', page: 2);
    expect(page.foods.single.fdcId, 123);
    expect(page.hasMore, true);
  });
  test('import sends only provider ID and preserves source', () async {
    final client = MockClient((r) async {
      expect(r.method, 'PUT');
      expect(r.url.path, '/api/v1/me/nutrition/catalog/123');
      expect(r.body, isEmpty);
      return http.Response(
        jsonEncode({
          'id': 'example-id',
          'name': 'Example',
          'kcalPer100g': 200,
          'proteinPer100g': 10,
          'carbsPer100g': 30,
          'fatPer100g': 4,
          'source': 'USDA_FDC',
        }),
        200,
      );
    });
    addTearDown(client.close);
    final food = await makeApi(client).importPublic(123);
    expect(food.source, 'USDA_FDC');
    expect(food.per100g.kcal, 200);
  });
  test('incomplete label and rate limit are explicit errors', () async {
    for (final status in [422, 429, 503]) {
      final client = MockClient((_) async => http.Response('', status));
      addTearDown(client.close);
      await expectLater(
        makeApi(client).importPublic(123),
        throwsA(
          isA<NutritionFailure>().having((e) => e.status, 'status', status),
        ),
      );
    }
  });
}
