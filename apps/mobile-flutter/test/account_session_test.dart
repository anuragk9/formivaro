import 'dart:convert';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formivaro/src/account_session.dart';

class MemoryVault implements SessionVault {
  String? value;
  @override
  Future<String?> read() async => value;
  @override
  Future<void> write(String next) async {
    value = next;
  }

  @override
  Future<void> clear() async {
    value = null;
  }
}

void main() {
  final now = DateTime.utc(2026, 12, 7);
  TokenResponse response(
    String access,
    String? refresh, {
    DateTime? expires,
    String? id = 'fake-id',
  }) => TokenResponse(
    access,
    refresh,
    expires ?? now.add(const Duration(minutes: 5)),
    id,
    'Bearer',
    ['openid'],
    null,
  );

  test('release endpoints require HTTPS, debug accepts loopback only', () {
    expect(safeAccountEndpoint('http://127.0.0.1:8082', debug: true), isTrue);
    expect(
      safeAccountEndpoint(
        'http://localhost:8081/realms/formivaro',
        debug: false,
      ),
      isFalse,
    );
    expect(safeAccountEndpoint('http://example.com', debug: true), isFalse);
    expect(
      safeAccountEndpoint('https://user@example.com', debug: false),
      isFalse,
    );
    expect(
      safeAccountEndpoint('https://example.com?x=1', debug: false),
      isFalse,
    );
    expect(
      safeAccountEndpoint('https://api.example.com', debug: false),
      isTrue,
    );
  });

  test('memory-only login never stores a token', () async {
    final vault = MemoryVault()..value = 'old account';
    final session = AccountSession(vault: vault, clock: () => now);
    await session.accept(response('access-1', 'refresh-1'), remember: false);
    expect(vault.value, isNull);
    expect(await session.accessToken(), 'access-1');
  });

  test(
    'remember stores refresh and ID only; restoration rotates credentials',
    () async {
      final vault = MemoryVault();
      final session = AccountSession(vault: vault, clock: () => now);
      await session.accept(response('access-1', 'refresh-1'), remember: true);
      expect(jsonDecode(vault.value!), {
        'refresh': 'refresh-1',
        'id': 'fake-id',
      });
      final reopened = AccountSession(
        vault: vault,
        clock: () => now,
        refresh: (token) async {
          expect(token, 'refresh-1');
          return response('access-2', 'refresh-2', id: null);
        },
      );
      expect(await reopened.restore(), isTrue);
      expect(await reopened.accessToken(), 'access-2');
      expect(jsonDecode(vault.value!), {
        'refresh': 'refresh-2',
        'id': 'fake-id',
      });
    },
  );

  test(
    'near-expiry refresh retains old refresh token when provider omits replacement',
    () async {
      final vault = MemoryVault();
      var calls = 0;
      final session = AccountSession(
        vault: vault,
        clock: () => now,
        refresh: (token) async {
          calls++;
          expect(token, 'refresh-1');
          return response('access-2', null);
        },
      );
      await session.accept(
        response(
          'access-1',
          'refresh-1',
          expires: now.add(const Duration(seconds: 10)),
        ),
        remember: true,
      );
      expect(await session.accessToken(), 'access-2');
      expect(await session.accessToken(), 'access-2');
      expect(calls, 1);
      expect(jsonDecode(vault.value!)['refresh'], 'refresh-1');
    },
  );

  test('failed refresh clears cached credentials', () async {
    final vault = MemoryVault();
    final session = AccountSession(
      vault: vault,
      clock: () => now,
      refresh: (_) async => throw StateError('simulated failure'),
    );
    await session.accept(response('a', 'r', expires: now), remember: true);
    await expectLater(session.accessToken(), throwsA(isA<AccountFailure>()));
    expect(vault.value, isNull);
    expect(session.remembered, isFalse);
  });

  test(
    'malformed stored session is removed and sign-out clears memory and vault',
    () async {
      final vault = MemoryVault()..value = '{bad';
      final session = AccountSession(vault: vault, clock: () => now);
      await expectLater(session.restore(), throwsA(isA<AccountFailure>()));
      expect(vault.value, isNull);
      await session.accept(response('a', 'r'), remember: true);
      await session.clear();
      expect(vault.value, isNull);
      expect(session.idToken, isNull);
      expect(await session.restore(), isFalse);
    },
  );
}
