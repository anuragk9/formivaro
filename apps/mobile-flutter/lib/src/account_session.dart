import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

const mealRecoveryStorageKey = 'formivaro.pending.meal.v1';
const accountIssuer = String.fromEnvironment(
  'OIDC_ISSUER_URI',
  defaultValue: 'http://localhost:8081/realms/formivaro',
);
const accountBase = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://127.0.0.1:8082',
);
const accountRedirect = 'com.formivaro.formivaro:/oauthredirect';
const accountClientId = 'formivaro-mobile';

bool safeAccountEndpoint(String value, {required bool debug}) {
  final uri = Uri.tryParse(value);
  if (uri == null ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment ||
      value.endsWith('/'))
    return false;
  return uri.scheme == 'https' ||
      (debug &&
          uri.scheme == 'http' &&
          ['localhost', '127.0.0.1'].contains(uri.host));
}

class AccountFailure implements Exception {
  const AccountFailure(this.message);
  final String message;
}

abstract interface class SessionVault {
  Future<String?> read();
  Future<void> write(String value);
  Future<void> clear();
}

class DeviceSessionVault implements SessionVault {
  // Scope cached credentials to the configured identity provider and API.
  static const _key =
      'formivaro.session.v1:$accountIssuer:$accountClientId:$accountBase';
  final _storage = const FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );
  @override
  Future<String?> read() => _storage.read(key: _key);
  @override
  Future<void> write(String value) async {
    await _storage.write(key: _key, value: value);
    if (await read() != value) {
      throw const AccountFailure('Secure storage could not save the session.');
    }
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _key);
    await _storage.delete(key: mealRecoveryStorageKey);
    if (await read() != null) {
      throw const AccountFailure(
        'Could not clear saved session. Retry sign-out.',
      );
    }
  }
}

/// The access token is never persisted. Refresh and ID tokens are stored only
/// when the user explicitly opts in. UI serializes login/refresh/logout calls.
class AccountSession {
  AccountSession({
    SessionVault? vault,
    Future<TokenResponse> Function(String)? refresh,
    DateTime Function()? clock,
  }) : _vault = vault ?? DeviceSessionVault(),
       _refresh = refresh ?? _refreshNative,
       _clock = clock ?? DateTime.now;

  final SessionVault _vault;
  final Future<TokenResponse> Function(String) _refresh;
  final DateTime Function() _clock;
  String? _access, _refreshToken, _idToken;
  DateTime? _expires;
  bool _remember = false;
  bool get remembered => _remember;
  String? get idToken => _idToken;

  static void checkEndpoints() {
    if (kIsWeb ||
        ![
          TargetPlatform.iOS,
          TargetPlatform.android,
        ].contains(defaultTargetPlatform)) {
      throw const AccountFailure(
        'Account sign-in is available on Android and iOS only.',
      );
    }
    if (!safeAccountEndpoint(accountIssuer, debug: kDebugMode) ||
        !safeAccountEndpoint(accountBase, debug: kDebugMode)) {
      throw const AccountFailure(
        'HTTPS is required outside local debug development.',
      );
    }
  }

  static bool get insecure =>
      kDebugMode && Uri.parse(accountIssuer).scheme == 'http';
  static Future<TokenResponse> _refreshNative(String refresh) async {
    checkEndpoints();
    return const FlutterAppAuth().token(
      TokenRequest(
        accountClientId,
        accountRedirect,
        discoveryUrl: '$accountIssuer/.well-known/openid-configuration',
        refreshToken: refresh,
        scopes: ['openid'],
        allowInsecureConnections: insecure,
      ),
    );
  }

  Future<void> accept(TokenResponse response, {required bool remember}) async {
    await clear(); // Do not accidentally reuse another account's credentials.
    _remember = remember;
    try {
      await _update(response);
    } catch (_) {
      await clear();
      rethrow;
    }
  }

  Future<void> _update(TokenResponse response) async {
    final access = response.accessToken;
    if (access == null || access.isEmpty) {
      throw const AccountFailure('No access token received. Sign in again.');
    }
    final nextRefresh = response.refreshToken;
    final nextId = response.idToken;
    if (nextRefresh != null && nextRefresh.isNotEmpty)
      _refreshToken = nextRefresh;
    if (nextId != null && nextId.isNotEmpty) _idToken = nextId;
    if (_remember) {
      if (_refreshToken == null) {
        throw const AccountFailure(
          'No refresh token received. Try signing in without remembering this device.',
        );
      }
      await _vault.write(
        jsonEncode({'refresh': _refreshToken, 'id': _idToken}),
      );
    }
    _access = access;
    _expires = response.accessTokenExpirationDateTime;
  }

  Future<bool> restore() async {
    final raw = await _vault.read();
    if (raw == null) return false;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic> ||
          decoded['refresh'] is! String ||
          (decoded['refresh'] as String).isEmpty ||
          (decoded['id'] != null && decoded['id'] is! String)) {
        throw const FormatException('Invalid saved session');
      }
      _refreshToken = decoded['refresh'] as String;
      _idToken = decoded['id'] as String?;
      _remember = true;
      await _update(await _refresh(_refreshToken!));
      return true;
    } catch (_) {
      await clear();
      throw const AccountFailure(
        'Saved session could not be restored. Sign in again.',
      );
    }
  }

  Future<String> accessToken() async {
    final expiry = _expires;
    if (_access != null &&
        (expiry == null ||
            expiry.isAfter(_clock().add(const Duration(seconds: 30)))))
      return _access!;
    if (_refreshToken == null) {
      await clear();
      throw const AccountFailure('Session expired. Sign in again.');
    }
    try {
      await _update(await _refresh(_refreshToken!));
      return _access!;
    } catch (_) {
      await clear();
      throw const AccountFailure('Session refresh failed. Sign in again.');
    }
  }

  void forgetMemory() {
    _access = null;
    _refreshToken = null;
    _idToken = null;
    _expires = null;
    _remember = false;
  }

  Future<void> clear() async {
    forgetMemory();
    await _vault.clear();
  }
}
