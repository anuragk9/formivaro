import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formivaro/src/account_session.dart';
import 'package:formivaro/src/authenticated_home.dart';
import 'package:formivaro/src/nutrition_api.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('home requires verified adult and saved onboarding', () {
    bool eligible({
      bool loaded = true,
      bool verified = true,
      bool saved = true,
      bool attested = true,
      String? zone = 'UTC',
    }) => canEnterFitnessHome(
      loaded: loaded,
      verified: verified,
      saved: saved,
      attested: attested,
      timeZone: zone,
    );
    expect(eligible(), isTrue);
    expect(eligible(loaded: false), isFalse);
    expect(eligible(verified: false), isFalse);
    expect(eligible(saved: false), isFalse);
    expect(eligible(attested: false), isFalse);
    expect(eligible(zone: null), isFalse);
  });
  testWidgets('dashboard uses server totals and nutrition action refreshes', (
    tester,
  ) async {
    var requests = 0, opened = 0, edited = 0, signedOut = 0;
    final client = MockClient((request) async {
      requests++;
      expect(request.headers['authorization'], 'Bearer fake-test-token');
      expect(request.url.path, startsWith('/api/v1/me/nutrition/days/'));
      return http.Response(
        jsonEncode({
          'date': request.url.pathSegments.last,
          'entries': [],
          'totals': {
            'kcal': requests == 1 ? 125 : 225,
            'protein': 10,
            'carbs': 20,
            'fat': 5,
          },
        }),
        200,
      );
    });
    addTearDown(client.close);
    final api = NutritionApi(
      client: client,
      token: () async => 'fake-test-token',
      checkEndpoints: () {},
    );
    await tester.pumpWidget(
      MaterialApp(
        home: AuthenticatedHome(
          session: AccountSession(),
          timeZone: 'UTC',
          goal: 'General fitness',
          equipment: 'Gym',
          days: const {0, 2, 4},
          duration: 45,
          apiOverride: api,
          openNutrition: () async {
            opened++;
          },
          editPreferences: () {
            edited++;
          },
          signOut: () async {
            signedOut++;
          },
          accessLost: (_) async {
            fail('Unexpected access loss');
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('125 kcal'), findsOneWidget);
    expect(find.text('225 kcal'), findsNothing);
    await tester.tap(find.text('Nutrition'));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(requests, 2);
    expect(find.text('225 kcal'), findsOneWidget);
    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit fitness preferences'));
    expect(edited, 1);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(signedOut, 1);
  });
  testWidgets('403 never displays fake nutrition totals', (tester) async {
    String? failure;
    final client = MockClient((_) async => http.Response('', 403));
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        home: AuthenticatedHome(
          session: AccountSession(),
          timeZone: 'UTC',
          goal: 'General fitness',
          equipment: 'Gym',
          days: const {0},
          duration: 30,
          apiOverride: NutritionApi(
            client: client,
            token: () async => 'test',
            checkEndpoints: () {},
          ),
          openNutrition: () async {},
          editPreferences: () {},
          signOut: () async {},
          accessLost: (reason) async {
            failure = reason;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(failure, isNotNull);
    expect(find.text('0 kcal'), findsNothing);
  });
}
