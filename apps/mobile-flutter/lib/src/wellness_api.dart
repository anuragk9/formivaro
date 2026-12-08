import 'dart:convert';
import 'package:http/http.dart' as http;
import 'nutrition_api.dart';

class WellnessDay {
  const WellnessDay(this.date, this.waterMl, this.weightKg, this.version);
  factory WellnessDay.fromJson(Map<String, dynamic> j) => WellnessDay(
    j['date'] as String,
    j['waterMl'] as int?,
    (j['weightKg'] as num?)?.toDouble(),
    j['version'] as int,
  );
  final String date;
  final int? waterMl;
  final double? weightKg;
  final int version;
}

class WellnessHistory {
  WellnessHistory.fromJson(Map<String, dynamic> j)
    : from = j['from'] as String,
      to = j['to'] as String,
      days = (j['days'] as List)
          .map((v) => WellnessDay.fromJson(v as Map<String, dynamic>))
          .toList();
  final String from, to;
  final List<WellnessDay> days;
  WellnessDay? day(String date) {
    for (final value in days) {
      if (value.date == date) return value;
    }
    return null;
  }
}

class WellnessApi {
  WellnessApi(this.transport);
  final NutritionApi transport;
  Future<Map<String, dynamic>> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
  }) async {
    transport.checkEndpoints();
    final token = await transport.token();
    final req =
        http.Request(
            method,
            Uri.parse(
              '${transport.base}/api/v1/me/wellness$path',
            ).replace(queryParameters: query),
          )
          ..followRedirects = false
          ..headers['Authorization'] = 'Bearer $token'
          ..headers['Accept'] = 'application/json';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }
    final http.Response res;
    try {
      res = await (() async => http.Response.fromStream(
        await transport.client.send(req),
      ))().timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const NutritionFailure(
        'Connection interrupted. Refresh the daily log before editing again.',
      );
    }
    if (res.statusCode == 200) {
      try {
        return jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
      } catch (_) {
        throw const NutritionFailure(
          'Invalid wellness response. Refresh before editing.',
        );
      }
    }
    throw NutritionFailure(switch (res.statusCode) {
      401 => 'Sign in again.',
      403 => 'Verified adult eligibility required.',
      400 => 'Invalid wellness values or date.',
      409 => 'Daily log changed. Refresh before editing.',
      _ => 'Wellness service unavailable (HTTP ${res.statusCode}).',
    }, status: res.statusCode);
  }

  Future<WellnessHistory> history(int days) async => WellnessHistory.fromJson(
    await _request('GET', '/history', query: {'days': '$days'}),
  );
  Future<WellnessDay> save(WellnessDay day) async => WellnessDay.fromJson(
    await _request(
      'PUT',
      '/days/${day.date}',
      body: {
        'waterMl': day.waterMl,
        'weightKg': day.weightKg,
        'expectedVersion': day.version,
      },
    ),
  );
}
