import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:formivaro/src/account_session.dart';
import 'package:formivaro/src/authenticated_home.dart';
import 'package:formivaro/src/nutrition_api.dart';
import 'package:formivaro/src/nutrition_screen.dart';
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
  testWidgets(
    'nutrition stays in bottom navigation and preserves date; Today refreshes',
    (tester) async {
      var requests = 0, opened = 0, edited = 0, signedOut = 0;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/wellness/history')) {
          final now = accountToday('UTC');
          return http.Response(
            jsonEncode({
              'from': diaryDate(now.subtract(const Duration(days: 6))),
              'to': diaryDate(now),
              'days': [],
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/workout/plan')) {
          return http.Response(
            jsonEncode({
              'goal': 'General fitness',
              'experience': 'Beginner',
              'equipment': 'Gym',
              'days': [],
              'note': 'Starter plan',
            }),
            200,
          );
        }
        if (request.url.path.endsWith('/workout/exercises'))
          return http.Response('[]', 200);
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
      expect(opened, 0); // Never push the old full-screen route.
      expect(requests, 2);
      expect(find.byType(NutritionScreen), findsOneWidget);
      expect(find.byType(Scaffold), findsOneWidget);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      expect(find.byTooltip('Back to account'), findsNothing);
      expect(find.text('Fuel your day'), findsOneWidget);
      expect(find.text('225 kcal'), findsWidgets);
      await tester.tap(find.byTooltip('Previous day'));
      await tester.pumpAndSettle();
      final previous = diaryDate(
        accountToday('UTC').subtract(const Duration(days: 1)),
      );
      expect(find.text(previous), findsOneWidget);
      expect(requests, 3);
      await tester.tap(find.text('Workout'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        2,
      );
      expect(find.text('Your workout space'), findsOneWidget);
      await tester.tap(find.text('Nutrition'));
      await tester.pumpAndSettle();
      expect(find.text(previous), findsOneWidget);
      expect(requests, 3); // Tab state was retained, no extra diary load.
      await tester.tap(find.text('Today'));
      await tester.pumpAndSettle();
      expect(requests, 4);
      expect(find.text('225 kcal'), findsOneWidget);
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit fitness preferences'));
      expect(edited, 1);
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      expect(signedOut, 1);
    },
  );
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
  testWidgets(
    'Log food selects Nutrition and diary denial invokes account guard',
    (tester) async {
      var requests = 0, legacyOpened = 0;
      String? failure;
      final client = MockClient((request) async {
        if (request.url.path.endsWith('/wellness/history')) {
          final now = accountToday('UTC');
          return http.Response(
            jsonEncode({
              'from': diaryDate(now.subtract(const Duration(days: 6))),
              'to': diaryDate(now),
              'days': [],
            }),
            200,
          );
        }
        requests++;
        if (requests > 1) return http.Response('', 403);
        return http.Response(
          jsonEncode({
            'date': request.url.pathSegments.last,
            'entries': [],
            'totals': {'kcal': 100, 'protein': 5, 'carbs': 10, 'fat': 2},
          }),
          200,
        );
      });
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
            openNutrition: () async {
              legacyOpened++;
            },
            editPreferences: () {},
            signOut: () async {},
            accessLost: (reason) async {
              failure = reason;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Log food'));
      await tester.tap(find.text('Log food'));
      await tester.pumpAndSettle();
      expect(legacyOpened, 0);
      expect(failure, isNotNull);
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        1,
      );
      expect(find.text('Logged energy'), findsNothing);
    },
  );
}
