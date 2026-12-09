import 'dart:convert';
import 'package:http/http.dart' as http;
import 'nutrition_api.dart';

class WorkoutApi {
  WorkoutApi(this.transport);
  final NutritionApi transport;
  Future<dynamic> request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, Object>? data,
  }) async {
    transport.checkEndpoints();
    final token = await transport.token();
    final req =
        http.Request(
            method,
            Uri.parse(
              '${transport.base}/api/v1/me/workout$path',
            ).replace(queryParameters: query),
          )
          ..followRedirects = false
          ..headers['Authorization'] = 'Bearer $token'
          ..headers['Accept'] = 'application/json';
    if (data != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(data);
    }
    final http.Response res;
    try {
      res = await (() async => http.Response.fromStream(
        await transport.client.send(req),
      ))().timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const NutritionFailure(
        'Connection interrupted. Retry the same set.',
      );
    }
    if (res.statusCode == 204) return null;
    if (res.statusCode == 200) {
      try {
        return jsonDecode(utf8.decode(res.bodyBytes));
      } catch (_) {
        throw const NutritionFailure('Invalid workout response.');
      }
    }
    throw NutritionFailure(switch (res.statusCode) {
      401 => 'Sign in again.',
      403 => 'Verified adult eligibility required.',
      400 => 'Invalid set or date.',
      409 => 'Conflicting record or missing preferences.',
      429 => 'Too many requests.',
      _ => 'Workout service unavailable (HTTP ${res.statusCode}).',
    }, status: res.statusCode);
  }

  Future<Map<String, dynamic>> plan({String split = 'FULL_BODY'}) async =>
      await request(
            'GET',
            '/plan',
            query: split == 'FULL_BODY' ? null : {'split': split},
          )
          as Map<String, dynamic>;
  Future<List<Map<String, dynamic>>> exercises() async =>
      (await request('GET', '/exercises') as List).cast<Map<String, dynamic>>();
  Future<Map<String, dynamic>> history({int days = 7, String? end}) async =>
      await request(
            'GET',
            '/history',
            query: {'days': '$days', if (end != null) 'end': end},
          )
          as Map<String, dynamic>;
  Future<Map<String, dynamic>> save(
    String id,
    Map<String, Object> data,
  ) async =>
      await request('PUT', '/sets/$id', data: data) as Map<String, dynamic>;
  Future<void> remove(String id) async {
    await request('DELETE', '/sets/$id');
  }
}
