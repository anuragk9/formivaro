import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'account_session.dart';

/// One durable, explicitly confirmed new diary entry. No tokens or photos stored.
/// Local JWT claims are only a device storage partition, never authorization.
class PendingMeal {
  const PendingMeal(this.owner, this.id, this.data);
  final String owner, id;
  final Map<String, Object?> data;
  String encode() => jsonEncode({'owner': owner, 'id': id, 'data': data});
  factory PendingMeal.decode(String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    final owner = j['owner'] as String;
    final id = j['id'] as String;
    final data = Map<String, Object?>.from(j['data'] as Map);
    if (owner.isEmpty ||
        !RegExp(r'^[0-9a-f-]{36}$').hasMatch(id) ||
        data['foodId'] is! String ||
        data['date'] is! String ||
        data['meal'] is! String ||
        data['grams'] is! num ||
        data['expectedVersion'] != null) {
      throw const FormatException('Invalid pending meal');
    }
    return PendingMeal(owner, id, data);
  }
}

String mealRecoveryOwner(String token) {
  final pieces = token.split('.');
  if (pieces.length != 3) throw const FormatException('Invalid session');
  final claims =
      jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(pieces[1]))))
          as Map<String, dynamic>;
  final sub = claims['sub'], iss = claims['iss'];
  if (sub is! String || sub.isEmpty || iss != accountIssuer) {
    throw const FormatException('Invalid session identity');
  }
  return jsonEncode([accountBase, iss, sub]);
}

class MealRecovery {
  MealRecovery({SessionVault? vault}) : _vault = vault ?? _MealVault();
  final SessionVault _vault;
  Future<PendingMeal?> read(String owner) async {
    final raw = await _vault.read();
    if (raw == null) return null;
    final meal = PendingMeal.decode(raw);
    if (meal.owner != owner)
      throw const FormatException('Different account pending data');
    return meal;
  }

  Future<void> reserve(PendingMeal meal) async {
    final existing = await read(meal.owner);
    if (existing != null && existing.encode() != meal.encode()) {
      throw StateError('Resolve previous pending meal first');
    }
    await _vault.write(meal.encode());
    if ((await read(meal.owner))?.encode() != meal.encode()) {
      throw StateError('Could not verify local meal recovery');
    }
  }

  Future<void> remove(PendingMeal meal) async {
    final existing = await read(meal.owner);
    if (existing == null) return;
    if (existing.encode() != meal.encode())
      throw StateError('Pending meal changed');
    await _vault.clear();
  }
}

class _MealVault implements SessionVault {
  final _storage = const FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );
  @override
  Future<String?> read() => _storage.read(key: mealRecoveryStorageKey);
  @override
  Future<void> write(String value) =>
      _storage.write(key: mealRecoveryStorageKey, value: value);
  @override
  Future<void> clear() => _storage.delete(key: mealRecoveryStorageKey);
}
