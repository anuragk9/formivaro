import 'dart:convert';
import 'dart:math';

import 'package:http/http.dart' as http;
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'account_session.dart';

String diaryDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime accountToday(String zone, {DateTime? now}) {
  tzdata.initializeTimeZones();
  final local = tz.TZDateTime.from(now ?? DateTime.now(), tz.getLocation(zone));
  return DateTime.utc(local.year, local.month, local.day);
}

DateTime earliestDiaryDate(DateTime today) {
  final year = today.year - 1;
  final last = DateTime.utc(year, today.month + 1, 0).day;
  final previous = DateTime.utc(year, today.month, min(last, today.day));
  return previous.add(const Duration(days: 1));
}

String newNutritionId() {
  final random = Random.secure();
  final bytes = List<int>.generate(16, (_) => random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}

const mealNames = {
  'BREAKFAST': 'Breakfast',
  'LUNCH': 'Lunch',
  'DINNER': 'Dinner',
  'SNACK': 'Snacks',
};

class Nutrients {
  const Nutrients(this.kcal, this.protein, this.carbs, this.fat);
  factory Nutrients.fromJson(Map<String, dynamic> j) => Nutrients(
    (j['kcal'] as num).toDouble(),
    (j['protein'] as num).toDouble(),
    (j['carbs'] as num).toDouble(),
    (j['fat'] as num).toDouble(),
  );
  final double kcal, protein, carbs, fat;
}

class PersonalFood {
  PersonalFood.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      name = j['name'] as String,
      source = j['source'] as String? ?? 'USER_PROVIDED',
      per100g = Nutrients(
        (j['kcalPer100g'] as num).toDouble(),
        (j['proteinPer100g'] as num).toDouble(),
        (j['carbsPer100g'] as num).toDouble(),
        (j['fatPer100g'] as num).toDouble(),
      );
  final String id, name, source;
  final Nutrients per100g;
}

class PublicFoodHit {
  PublicFoodHit.fromJson(Map<String, dynamic> j)
    : fdcId = j['fdcId'] as int,
      name = j['name'] as String,
      dataType = j['dataType'] as String;
  final int fdcId;
  final String name, dataType;
}

class PublicFoodPage {
  PublicFoodPage.fromJson(Map<String, dynamic> j)
    : foods = (j['foods'] as List)
          .map((e) => PublicFoodHit.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasMore = j['hasMore'] as bool;
  final List<PublicFoodHit> foods;
  final bool hasMore;
}

class IndianFoodHit {
  IndianFoodHit.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      name = j['name'] as String,
      serving = j['serving'] as String,
      servingGrams = (j['servingGrams'] as num).toDouble(),
      kcal = (j['kcalPer100g'] as num).toDouble();
  final String id, name, serving;
  final double servingGrams, kcal;
}

class IndianFoodPage {
  IndianFoodPage.fromJson(Map<String, dynamic> j)
    : foods = (j['foods'] as List)
          .map((e) => IndianFoodHit.fromJson(e as Map<String, dynamic>))
          .toList(),
      hasMore = j['hasMore'] as bool;
  final List<IndianFoodHit> foods;
  final bool hasMore;
}

class PhotoSuggestion {
  PhotoSuggestion.fromJson(Map<String, dynamic> j)
    : name = j['name'] as String,
      grams = (j['estimatedGrams'] as num?)?.toDouble();
  final String name;
  final double? grams;
}

class DiaryEntry {
  DiaryEntry.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      foodId = j['foodId'] as String,
      foodName = j['foodName'] as String,
      date = j['date'] as String,
      meal = j['meal'] as String,
      grams = (j['grams'] as num).toDouble(),
      version = j['version'] as int,
      nutrients = Nutrients.fromJson(j['nutrients'] as Map<String, dynamic>);
  final String id, foodId, foodName, date, meal;
  final double grams;
  final int version;
  final Nutrients nutrients;
}

class NutritionDay {
  NutritionDay.fromJson(Map<String, dynamic> j)
    : date = j['date'] as String,
      entries = (j['entries'] as List)
          .map((e) => DiaryEntry.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      totals = Nutrients.fromJson(j['totals'] as Map<String, dynamic>),
      goalKcal = j['goalKcal'] as int?,
      goalVersion = j['goalVersion'] as int? ?? -1;
  final String date;
  final List<DiaryEntry> entries;
  final Nutrients totals;
  final int? goalKcal;
  final int goalVersion;
}

class MealTemplateItem {
  MealTemplateItem.fromJson(Map<String, dynamic> j)
    : foodId = j['foodId'] as String,
      foodName = j['foodName'] as String,
      grams = (j['grams'] as num).toDouble();
  final String foodId, foodName;
  final double grams;
}

class MealTemplate {
  MealTemplate.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      name = j['name'] as String,
      items = (j['items'] as List)
          .map((e) => MealTemplateItem.fromJson(e as Map<String, dynamic>))
          .toList();
  final String id, name;
  final List<MealTemplateItem> items;
}

class NutritionFailure implements Exception {
  const NutritionFailure(this.message, {this.status});
  final String message;
  final int? status;
  bool get blocked => status == 401 || status == 403;
  bool get uncertain =>
      status == null || status! >= 500 || status == 429 || status == 408;
}

class NutritionApi {
  NutritionApi({
    required this.token,
    required this.client,
    this.base = accountBase,
    this.checkEndpoints = AccountSession.checkEndpoints,
  });
  final Future<String> Function() token;
  final http.Client client;
  final String base;
  final void Function() checkEndpoints;

  Future<dynamic> _request(
    String method,
    String path, {
    Map<String, String>? query,
    Object? data,
  }) async {
    checkEndpoints();
    final access = await token();
    final uri = Uri.parse(
      '$base/api/v1/me/nutrition$path',
    ).replace(queryParameters: query);
    final req = http.Request(method, uri)
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $access'
      ..headers['Accept'] = 'application/json';
    if (data != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(data);
    }
    final http.Response response;
    try {
      response = await (() async => http.Response.fromStream(
        await client.send(req),
      ))().timeout(const Duration(seconds: 15));
    } catch (_) {
      throw const NutritionFailure(
        'Connection interrupted. Retry the same operation.',
      );
    }
    if (response.statusCode == 204) return null;
    if (response.statusCode == 200) {
      try {
        return jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {
        throw const NutritionFailure(
          'Invalid server response. Retry or refresh.',
        );
      }
    }
    final code = response.statusCode;
    final message = switch (code) {
      400 => 'Invalid nutrition values or date. Check the input.',
      401 => 'Session expired. Sign in again.',
      403 =>
        'Nutrition access is unavailable. Adult eligibility and an active account are required.',
      404 => 'Record not found. Refresh your diary.',
      409 => 'The record changed or already exists. Refresh before editing.',
      422 =>
        'This food does not have a complete supported nutrition label. Choose another food.',
      429 => 'Too many requests. Try again later.',
      503 =>
        'Nutrition service temporarily unavailable. Try again or use saved foods.',
      _ => 'Nutrition service returned HTTP $code. Try again.',
    };
    throw NutritionFailure(message, status: code);
  }

  /// Maps exact external record keys to already-starred personal UUIDs.
  Future<Map<String, String>> favoriteSources() async {
    final rows = await _request('GET', '/favorite-sources') as List;
    return {
      for (final row in rows)
        if (row['fdcId'] != null)
          'usda:${row['fdcId']}': row['foodId'] as String
        else if (row['indianId'] != null)
          'indian:${row['indianId']}': row['foodId'] as String,
    };
  }

  Future<Set<String>> favorites() async =>
      (await _request('GET', '/favorites') as List).cast<String>().toSet();
  Future<List<PersonalFood>> favoriteFoods(String q, {int offset = 0}) async =>
      (await _request(
                'GET',
                '/favorite-foods',
                query: {'q': q, 'offset': '$offset'},
              )
              as List)
          .map((e) => PersonalFood.fromJson(e as Map<String, dynamic>))
          .toList();
  Future<void> setFavorite(String id, bool value) async {
    await _request(value ? 'PUT' : 'DELETE', '/favorites/$id');
  }

  Future<Map<String, dynamic>> goal() async =>
      await _request('GET', '/goal') as Map<String, dynamic>;
  Future<void> setGoal(int? kcal, int version) async {
    if (kcal == null) {
      await _request('DELETE', '/goal', query: {'expectedVersion': '$version'});
    } else {
      await _request(
        'PUT',
        '/goal',
        data: {'kcal': kcal, 'expectedVersion': version},
      );
    }
  }

  Future<void> batch(List<Map<String, Object?>> entries) async {
    await _request('POST', '/batch', data: entries);
  }

  Future<NutritionDay> day(String date) async => NutritionDay.fromJson(
    await _request('GET', '/days/$date') as Map<String, dynamic>,
  );
  Future<List<PersonalFood>> search(
    String q, {
    int offset = 0,
    int limit = 30,
  }) async =>
      (await _request(
                'GET',
                '/foods',
                query: {'q': q, 'offset': '$offset', 'limit': '$limit'},
              )
              as List)
          .map((e) => PersonalFood.fromJson(e as Map<String, dynamic>))
          .toList();
  Future<PublicFoodPage> searchPublic(String q, {int page = 1}) async =>
      PublicFoodPage.fromJson(
        await _request('GET', '/catalog', query: {'q': q, 'page': '$page'})
            as Map<String, dynamic>,
      );
  Future<PersonalFood> importPublic(int fdcId) async => PersonalFood.fromJson(
    await _request('PUT', '/catalog/$fdcId') as Map<String, dynamic>,
  );
  Future<IndianFoodPage> searchIndian(String q, {int page = 1}) async =>
      IndianFoodPage.fromJson(
        await _request('GET', '/indian', query: {'q': q, 'page': '$page'})
            as Map<String, dynamic>,
      );
  Future<PersonalFood> importIndian(String id) async => PersonalFood.fromJson(
    await _request('PUT', '/indian/${Uri.encodeComponent(id)}')
        as Map<String, dynamic>,
  );
  Future<bool> photoEnabled() async =>
      (await _request('GET', '/photo-suggestions')
          as Map<String, dynamic>)['enabled'] ==
      true;
  Future<List<PhotoSuggestion>> scanPhoto(List<int> bytes) async {
    checkEndpoints();
    if (bytes.isEmpty || bytes.length > 1000000)
      throw const NutritionFailure('Use a JPEG or PNG under 1 MB.');
    final access = await token();
    final req =
        http.MultipartRequest(
            'POST',
            Uri.parse('$base/api/v1/me/nutrition/photo-suggestions'),
          )
          ..followRedirects = false
          ..headers['Authorization'] = 'Bearer $access'
          ..fields['consent'] = 'true'
          ..files.add(
            http.MultipartFile.fromBytes(
              'image',
              bytes,
              filename: 'meal-photo',
            ),
          );
    final http.Response response;
    try {
      response = await (() async => http.Response.fromStream(
        await client.send(req),
      ))().timeout(const Duration(seconds: 40));
    } catch (_) {
      throw const NutritionFailure(
        'Photo request interrupted. No meal was logged.',
      );
    }
    if (response.statusCode != 200)
      throw NutritionFailure(
        'Photo scan unavailable (HTTP ${response.statusCode}). Try a smaller photo or log manually.',
        status: response.statusCode,
      );
    try {
      final result =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      return (result['items'] as List)
          .map((e) => PhotoSuggestion.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      throw const NutritionFailure(
        'Invalid photo recognition response. No meal was logged.',
      );
    }
  }

  Future<List<MealTemplate>> templates() async =>
      (await _request('GET', '/templates') as List)
          .map((e) => MealTemplate.fromJson(e as Map<String, dynamic>))
          .toList();
  Future<void> saveTemplate(
    String id,
    String name,
    List<Map<String, Object?>> items,
  ) async {
    await _request(
      'PUT',
      '/templates/$id',
      data: {'name': name, 'items': items},
    );
  }

  Future<void> deleteTemplate(String id) async {
    await _request('DELETE', '/templates/$id');
  }

  Future<PersonalFood> createFood(String id, Map<String, Object?> data) async =>
      PersonalFood.fromJson(
        await _request('PUT', '/foods/$id', data: data) as Map<String, dynamic>,
      );
  Future<DiaryEntry> saveEntry(String id, Map<String, Object?> data) async =>
      DiaryEntry.fromJson(
        await _request('PUT', '/entries/$id', data: data)
            as Map<String, dynamic>,
      );
  Future<void> deleteEntry(String id, int version) async {
    await _request(
      'DELETE',
      '/entries/$id',
      query: {'expectedVersion': '$version'},
    );
  }
}

// The server uses decimal values to three places. Disallow scientific notation,
// non-finite values and hidden precision before sending JSON.
double? nutritionNumber(
  String text, {
  required double max,
  bool positive = false,
}) {
  final s = text.trim();
  if (!RegExp(r'^\d+(\.\d{1,3})?$').hasMatch(s)) return null;
  final n = double.tryParse(s);
  if (n == null || !n.isFinite || n > max || (positive && n <= 0)) return null;
  return n;
}
