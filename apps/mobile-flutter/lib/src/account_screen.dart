import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_appauth/flutter_appauth.dart';
import 'package:http/http.dart' as http;
import 'design.dart';
import 'account_session.dart';
import 'nutrition_screen.dart';
import 'authenticated_home.dart';
import 'privacy_screen.dart';

/// Development account screen with opt-in native secure session storage.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, this.onThemeChanged});
  final ValueChanged<ThemeMode>? onThemeChanged;
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  static const goals = [
    'General fitness',
    'Build strength',
    'Improve endurance',
    'Mobility',
    'Build muscle',
  ];
  static const levels = ['Beginner', 'Intermediate', 'Advanced'];
  static const equipmentOptions = [
    'Home / no equipment',
    'Home / equipment',
    'Gym',
  ];
  final auth = const FlutterAppAuth();
  final client = http.Client();
  final session = AccountSession();

  // Phase 2A.3 authenticated root
  String? nutritionTimeZone;
  bool savedPreferences = false, showHome = false;
  bool get homeAllowed => canEnterFitnessHome(
    loaded: loaded,
    verified: verified,
    saved: savedPreferences,
    attested: attested,
    timeZone: nutritionTimeZone,
  );
  bool remember = false;
  bool busy = false, attested = false, loaded = false, verified = false;
  String message = '',
      goal = goals.first,
      level = levels.first,
      equipment = equipmentOptions.first;
  int duration = 30;
  final days = <int>{0, 2, 4};

  @override
  void initState() {
    super.initState();
    restore();
  }

  void resetPreferences() {
    nutritionTimeZone = null;
    savedPreferences = false;
    showHome = false;
    loaded = false;
    verified = false;
    attested = false;
    goal = goals.first;
    level = levels.first;
    equipment = equipmentOptions.first;
    duration = 30;
    days
      ..clear()
      ..addAll([0, 2, 4]);
  }

  Future<void> clearAfterFailure() async {
    resetPreferences();
    try {
      await session.clear();
    } catch (_) {
      message =
          'Could not clear saved session. Retry clearing the device session.';
    }
  }

  Future<void> restore() async {
    setState(() {
      busy = true;
      message = '';
    });
    try {
      AccountSession.checkEndpoints();
      if (await session.restore()) {
        remember = true;
        await loadAccount();
      }
    } on AccountFailure catch (e) {
      message = e.message;
      await clearAfterFailure();
    } catch (_) {
      message = 'Could not restore the saved account. Sign in again.';
      await clearAfterFailure();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<http.Response> request(
    String path, {
    String method = 'GET',
    Map<String, Object?>? data,
  }) async {
    AccountSession.checkEndpoints();
    final token = await session.accessToken();
    final req = http.Request(method, Uri.parse('$accountBase/api/v1/me$path'))
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $token'
      ..headers['Accept'] = 'application/json';
    if (data != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(data);
    }
    final response = await (() async => http.Response.fromStream(
      await client.send(req),
    ))().timeout(const Duration(seconds: 15));
    if (response.statusCode == 401 || response.statusCode == 403) {
      resetPreferences();
      await session.clear();
      throw const AccountFailure(
        'Session expired or account unavailable. Sign in again.',
      );
    }
    if (response.statusCode != 200 && response.statusCode != 204) {
      throw _AccountHttpFailure(
        'Server returned HTTP ${response.statusCode}. Check the backend and try again.',
      );
    }
    return response;
  }

  Future<void> loadAccount() async {
    resetPreferences();
    final response = await request('/provision', method: 'POST');
    final profile = jsonDecode(response.body) as Map<String, dynamic>;
    verified = profile['adultVerified'] == true;
    nutritionTimeZone = profile['timeZone'] as String?;
    final preferences = await request('/preferences');
    if (preferences.statusCode == 200) {
      final p = jsonDecode(preferences.body) as Map<String, dynamic>;
      goal = p['goal'] as String;
      level = p['experience'] as String;
      equipment = p['equipment'] as String;
      duration = p['durationMinutes'] as int;
      days
        ..clear()
        ..addAll((p['days'] as List).cast<int>());
      attested = p['adultAttested'] == true;
    }
    loaded = true;
    savedPreferences = preferences.statusCode == 200;
    showHome = homeAllowed;
    message = preferences.statusCode == 200
        ? 'Saved preferences loaded.'
        : 'Welcome! Set your preferences.';
  }

  Future<void> signIn() async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
      resetPreferences();
    });
    try {
      AccountSession.checkEndpoints();
      await session.clear();
      final result = await auth.authorizeAndExchangeCode(
        AuthorizationTokenRequest(
          accountClientId,
          accountRedirect,
          discoveryUrl: '$accountIssuer/.well-known/openid-configuration',
          scopes: ['openid'],
          promptValues: ['login'],
          allowInsecureConnections: AccountSession.insecure,
        ),
      );
      if (!mounted) return;
      await session.accept(result, remember: remember);
      await loadAccount();
    } on FlutterAppAuthUserCancelledException {
      message = 'Sign-in cancelled.';
      await clearAfterFailure();
    } on AccountFailure catch (e) {
      message = e.message;
      await clearAfterFailure();
    } catch (_) {
      message = 'Sign-in failed. Check Keycloak, secure storage and backend.';
      await clearAfterFailure();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  // Phase 2A.2 nutrition route
  Future<void> openNutrition() async {
    final zone = nutritionTimeZone;
    if (busy || !loaded || !verified || zone == null) return;
    final ended = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => NutritionScreen(session: session, timeZone: zone),
      ),
    );
    if (!mounted) return;
    if (ended == true) {
      setState(() {
        busy = true;
        message = 'Session ended. Sign in again.';
      });
      await clearAfterFailure();
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openPrivacy() async {
    if (busy || !loaded) return;
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => PrivacyScreen(session: session)),
    );
    if (mounted && result != null) {
      await accessLost(
        result == 'UNKNOWN'
            ? 'Deletion result unknown. Contact the operator to check status.'
            : 'Fitness data deleted. Account identity cleanup is pending.',
      );
    }
  }

  // Release 6.3 account time zone selector
  static const accountZones = <String, String>{
    'Asia/Kolkata': 'India (IST, UTC+05:30)',
    'UTC': 'UTC',
    'Asia/Dubai': 'Dubai',
    'Asia/Kathmandu': 'Nepal',
    'Asia/Dhaka': 'Bangladesh',
    'Asia/Singapore': 'Singapore',
    'Asia/Tokyo': 'Tokyo',
    'Australia/Sydney': 'Sydney',
    'Pacific/Auckland': 'Auckland',
    'Europe/London': 'London',
    'Europe/Paris': 'Paris',
    'America/New_York': 'New York',
    'America/Chicago': 'Chicago',
    'America/Denver': 'Denver',
    'America/Los_Angeles': 'Los Angeles',
  };

  Future<void> changeAccountTimeZone() async {
    if (busy || !loaded) return;
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Choose your time zone'),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Text(
              'Selecting a zone saves it to your account. Existing diary dates are unchanged. Review and save reminders again after changing zones.',
            ),
          ),
          for (final zone in accountZones.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(zone.key),
              child: Text(
                zone.key == nutritionTimeZone
                    ? '${zone.value} (current)'
                    : zone.value,
              ),
            ),
        ],
      ),
    );
    if (!mounted ||
        selected == null ||
        selected == nutritionTimeZone ||
        busy ||
        !loaded)
      return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final response = await request(
        '/time-zone',
        method: 'PUT',
        data: {'timeZone': selected},
      );
      final profile = jsonDecode(response.body) as Map<String, dynamic>;
      if (profile['timeZone'] != selected)
        throw StateError('Time zone response mismatch');
      if (!mounted) return;
      setState(() {
        nutritionTimeZone = selected;
        message = 'Time zone saved. Review and save reminders again.';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Time zone saved: ${accountZones[selected]}. Review reminders.',
          ),
        ),
      );
    } catch (_) {
      // If the write outcome is uncertain, reload before allowing dated writes.
      try {
        if (!loaded) throw StateError('Session unavailable');
        final response = await request('');
        final profile = jsonDecode(response.body) as Map<String, dynamic>;
        final actual = profile['timeZone'] as String;
        if (mounted)
          setState(() {
            nutritionTimeZone = actual;
            message =
                'Checked saved time zone: $actual. Review reminders before continuing.';
          });
      } catch (_) {
        if (mounted) {
          message =
              'Could not confirm your time zone. Sign in again before logging fitness data.';
          await clearAfterFailure();
        }
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    if (busy || !loaded || !attested || days.isEmpty) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      await request(
        '/preferences',
        method: 'PUT',
        data: {
          'goal': goal,
          'experience': level,
          'equipment': equipment,
          'days': (days.toList()..sort()),
          'durationMinutes': duration,
          'adultAttested': true,
        },
      );
      savedPreferences = true;
      showHome = homeAllowed;
      message = showHome
          ? 'Preferences saved to your account.'
          : 'Preferences saved. Adult verification must be completed before fitness access.';
      if (mounted && showHome) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You’re all set! Preferences saved.')),
        );
      }
    } on _AccountHttpFailure catch (e) {
      message = e.message;
    } on AccountFailure catch (e) {
      message = e.message;
      await clearAfterFailure();
    } catch (_) {
      message = 'Could not save. Check your connection and retry.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> accessLost(String reason) async {
    if (!mounted) return;
    setState(() {
      busy = true;
      message = reason;
      resetPreferences();
    });
    await clearAfterFailure();
    if (mounted) setState(() => busy = false);
  }

  Future<void> cancelEdit() async {
    if (busy) return;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      await loadAccount();
    } on AccountFailure catch (e) {
      message = e.message;
      await clearAfterFailure();
    } catch (_) {
      message = 'Could not reload preferences. Sign in again.';
      await clearAfterFailure();
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> signOut({bool browser = true}) async {
    if (busy) return;
    final hint = session.idToken;
    setState(() {
      busy = true;
      message = '';
      resetPreferences();
      remember = false;
    });
    try {
      await session.clear();
      message = 'Device session cleared.';
      if (browser && hint != null) {
        try {
          AccountSession.checkEndpoints();
          await auth.endSession(
            EndSessionRequest(
              idTokenHint: hint,
              discoveryUrl: '$accountIssuer/.well-known/openid-configuration',
              postLogoutRedirectUrl: accountRedirect,
              allowInsecureConnections: AccountSession.insecure,
            ),
          );
          message = 'Signed out of this device and completed browser logout.';
        } catch (_) {
          message = 'Device session cleared. Browser logout was not confirmed.';
        }
      } else {
        message = 'Device session cleared. Browser session may remain.';
      }
    } catch (_) {
      message =
          'Could not clear saved credentials. Retry clearing the device session.';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    session.forgetMemory();
    client.close();
    super.dispose();
  }

  Widget options(
    String title,
    List<String> values,
    String value,
    ValueChanged<String> change,
  ) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final item in values)
              ChoiceChip(
                label: Text(item),
                selected: item == value,
                onSelected: busy ? null : (_) => setState(() => change(item)),
              ),
          ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (showHome && homeAllowed) {
      return AuthenticatedHome(
        session: session,
        timeZone: nutritionTimeZone!,
        goal: goal,
        equipment: equipment,
        days: Set<int>.unmodifiable(days),
        duration: duration,
        openNutrition: openNutrition,
        editPreferences: () => setState(() => showHome = false),
        signOut: () => signOut(),
        accessLost: accessLost,
        onThemeChanged: widget.onThemeChanged,
      );
    }
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(loaded ? 'Fitness preferences' : 'Account sign-in'),
        ),
        body: SafeArea(
          child: PageBody(
            children: [
              SectionTitle(
                loaded ? 'Make it yours' : 'Welcome to Formivaro',
                subtitle: loaded
                    ? 'Choose your fitness preferences.'
                    : 'Your fitness. Your journey. No ads or subscriptions.',
              ),
              if (!loaded) ...[
                const Panel(
                  child: Notice(
                    'Local development sign-in. Use a test account only. Passwords are entered in the Keycloak browser, not Formivaro.',
                  ),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: CheckboxListTile(
                    value: remember,
                    onChanged: busy
                        ? null
                        : (v) => setState(() => remember = v ?? false),
                    title: const Text('Keep me signed in on this device'),
                    subtitle: const Text('Use only on a private device.'),
                  ),
                ),
                FilledButton.icon(
                  onPressed: busy ? null : signIn,
                  icon: const Icon(Icons.lock_outline),
                  label: const Text('Continue with secure sign-in'),
                ),
                TextButton(
                  onPressed: busy ? null : () => signOut(browser: false),
                  child: const Text('Clear saved device session'),
                ),
              ] else ...[
                FilledButton.icon(
                  onPressed: busy || !homeAllowed ? null : openNutrition,
                  icon: const Icon(Icons.restaurant_outlined),
                  label: const Text('Open nutrition diary'),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : openPrivacy,
                  icon: const Icon(Icons.privacy_tip_outlined),
                  label: const Text('Privacy & data'),
                ),
                if (!verified)
                  const Notice(
                    'Nutrition diary requires verified adult eligibility. Self-attestation does not unlock it.',
                  ),
                if (savedPreferences && verified)
                  TextButton(
                    onPressed: busy ? null : cancelEdit,
                    child: const Text('Return to dashboard without changes'),
                  ),

                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Account connected',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        session.remembered
                            ? 'Session remembered on this device'
                            : 'Session kept in memory only',
                      ),
                      Text(
                        verified
                            ? 'Adult verification recorded'
                            : 'Adult verification not completed',
                      ),
                      const SizedBox(height: 8),
                      const Notice(
                        'Fitness access requires verified adult eligibility. Workout generation is not connected yet.',
                      ),
                      Material(
                        type: MaterialType.transparency,
                        child: CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: attested,
                          onChanged: busy
                              ? null
                              : (v) => setState(() => attested = v ?? false),
                          title: const Text('I confirm I am 18 or older'),
                          subtitle: const Text(
                            'Self-attestation is not age verification.',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Time zone',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        accountZones[nutritionTimeZone] ??
                            nutritionTimeZone ??
                            'Not loaded',
                      ),
                      const Text(
                        'Used for daily fitness records and reminder times.',
                      ),
                      OutlinedButton.icon(
                        onPressed: busy || !loaded
                            ? null
                            : changeAccountTimeZone,
                        icon: const Icon(Icons.schedule),
                        label: const Text('Change time zone'),
                      ),
                    ],
                  ),
                ),
                options('Fitness goal', goals, goal, (v) => goal = v),
                options('Experience', levels, level, (v) => level = v),
                options(
                  'Equipment',
                  equipmentOptions,
                  equipment,
                  (v) => equipment = v,
                ),
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Preferred workout days'),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (var i = 0; i < 7; i++)
                            FilterChip(
                              label: Text(
                                [
                                  'Mon',
                                  'Tue',
                                  'Wed',
                                  'Thu',
                                  'Fri',
                                  'Sat',
                                  'Sun',
                                ][i],
                              ),
                              selected: days.contains(i),
                              onSelected: busy
                                  ? null
                                  : (v) => setState(() {
                                      if (v) {
                                        days.add(i);
                                      } else {
                                        days.remove(i);
                                      }
                                    }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text('Session duration: $duration min'),
                      Slider(
                        value: duration.toDouble(),
                        min: 15,
                        max: 90,
                        divisions: 5,
                        onChanged: busy
                            ? null
                            : (v) => setState(() => duration = v.round()),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: busy || !attested || days.isEmpty ? null : save,
                  child: const Text('Save preferences'),
                ),
                OutlinedButton(
                  onPressed: busy ? null : () => signOut(),
                  child: const Text('Sign out'),
                ),
              ],
              if (busy) const LinearProgressIndicator(),
              if (message.isNotEmpty)
                Semantics(liveRegion: true, child: Notice(message)),
              const Notice('Your account is private. No ads or subscriptions.'),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountHttpFailure implements Exception {
  const _AccountHttpFailure(this.message);
  final String message;
}
