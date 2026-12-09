import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'account_session.dart';
import 'design.dart';
import 'nutrition_api.dart';
import 'nutrition_screen.dart';
import 'workout_api.dart';
import 'workout_screen.dart';
import 'wellness_api.dart';
import 'wellness_panel.dart';
import 'device_activity.dart';
import 'privacy_screen.dart';
import 'reminder_screen.dart';

bool canEnterFitnessHome({
  required bool loaded,
  required bool verified,
  required bool saved,
  required bool attested,
  required String? timeZone,
}) =>
    loaded &&
    verified &&
    saved &&
    attested &&
    timeZone != null &&
    timeZone.isNotEmpty;

/// Only actual server records are shown. Unimplemented modules remain labelled.
class AuthenticatedHome extends StatefulWidget {
  const AuthenticatedHome({
    super.key,
    required this.session,
    required this.timeZone,
    required this.goal,
    required this.equipment,
    required this.days,
    required this.duration,
    required this.openNutrition,
    required this.editPreferences,
    required this.signOut,
    required this.accessLost,
    this.onThemeChanged,
    this.apiOverride,
  });
  final AccountSession session;
  final String timeZone, goal, equipment;
  final Set<int> days;
  final int duration;
  // Compatibility with the Phase 2A.3 account-screen constructor. Dashboard
  // navigation no longer invokes the legacy standalone diary route.
  final Future<void> Function() openNutrition;
  final Future<void> Function() signOut;
  final VoidCallback editPreferences;
  final Future<void> Function(String) accessLost;
  final ValueChanged<ThemeMode>? onThemeChanged;
  final NutritionApi? apiOverride;
  @override
  State<AuthenticatedHome> createState() => _AuthenticatedHomeState();
}

class _AuthenticatedHomeState extends State<AuthenticatedHome> {
  late final http.Client? _client = widget.apiOverride == null
      ? http.Client()
      : null;
  late final _api =
      widget.apiOverride ??
      NutritionApi(client: _client!, token: widget.session.accessToken);
  final _diaryKey = GlobalKey<NutritionScreenState>();
  bool _diaryMounted = false, _workoutMounted = false, _progressMounted = false;
  final _workoutKey = GlobalKey<WorkoutScreenState>();
  final _progressKey = GlobalKey<WorkoutScreenState>();
  late final _workoutApi = WorkoutApi(_api);
  late final _wellnessApi = WellnessApi(_api);
  WellnessHistory? _wellness;
  String _wellnessError = '', _activityMessage = '';
  DeviceActivity? _activity;
  String? _activityDate;
  int _wellnessDays = 7;
  bool _showWellness = false;
  NutritionDay? _day;
  bool _busy = false, _opening = false;
  String _error = '';
  int _tab = 0;
  bool get _locked => _busy || _opening;
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _client?.close();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted || _busy) return;
    setState(() {
      _busy = true;
      _error = '';
      _day = null;
    });
    try {
      final date = diaryDate(accountToday(widget.timeZone));
      final result = await _api.day(date);
      if (mounted) setState(() => _day = result);
      if (mounted) await _fetchWellness();
    } on AccountFailure catch (e) {
      if (mounted) await widget.accessLost(e.message);
    } on NutritionFailure catch (e) {
      if (mounted && e.blocked) {
        await widget.accessLost(e.message);
      } else if (mounted)
        setState(() => _error = e.message);
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Could not load today’s nutrition. Try refreshing.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _fetchWellness() async {
    if (!mounted) return;
    setState(() {
      _wellness = null;
      _wellnessError = '';
    });
    try {
      final result = await _wellnessApi.history(_wellnessDays);
      if (mounted) setState(() => _wellness = result);
    } on AccountFailure catch (e) {
      if (mounted) await widget.accessLost(e.message);
    } on NutritionFailure catch (e) {
      if (mounted && e.blocked)
        await widget.accessLost(e.message);
      else if (mounted)
        setState(() => _wellnessError = e.message);
    } catch (_) {
      if (mounted)
        setState(() => _wellnessError = 'Could not load wellness history.');
    }
  }

  Future<void> _loadWellness([int? days]) async {
    if (_locked || !mounted) return;
    setState(() {
      _busy = true;
      if (days != null) _wellnessDays = days;
    });
    try {
      await _fetchWellness();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveWellness(WellnessDay value) async {
    if (_locked || !mounted) return;
    setState(() {
      _busy = true;
      _wellnessError = '';
    });
    try {
      await _wellnessApi.save(value);
      if (mounted) await _fetchWellness();
    } on AccountFailure catch (e) {
      if (mounted) await widget.accessLost(e.message);
    } on NutritionFailure catch (e) {
      if (mounted && e.blocked)
        await widget.accessLost(e.message);
      else if (mounted)
        setState(() {
          _wellness = null;
          _wellnessError = e.message;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _wellness = null;
          _wellnessError = 'Save result unknown. Refresh before editing.';
        });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _readActivity() async {
    if (_locked || !mounted) return;
    final date = diaryDate(accountToday(widget.timeZone));
    setState(() {
      _busy = true;
      _activity = null;
      _activityDate = null;
      _activityMessage = '';
    });
    try {
      final value = await readDeviceActivity(widget.timeZone);
      if (mounted)
        setState(() {
          _activity = value;
          _activityDate = date;
          if (value.steps == null && value.activeKcal == null)
            _activityMessage =
                'No readable activity samples. Check permissions or add sample data on your device.';
        });
    } catch (_) {
      if (mounted)
        setState(
          () => _activityMessage =
              'Device activity unavailable. Check health permissions and device setup.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toggleProgress(bool wellness) {
    if (_locked ||
        !(_progressKey.currentState?.canLeaveTab ?? true) ||
        wellness == _showWellness)
      return;
    setState(() => _showWellness = wellness);
    if (wellness) _loadWellness();
  }

  void _selectTab(int value) {
    if (value == _tab || _opening) return;
    // The existing session manager does not serialize concurrent refreshes.
    // Avoid leaving an in-flight request or discarding an uncertain write.
    if (_busy ||
        (_tab == 1 && !(_diaryKey.currentState?.canLeaveTab ?? true)) ||
        (_tab == 2 && !(_workoutKey.currentState?.canLeaveTab ?? true)) ||
        (_tab == 3 && !(_progressKey.currentState?.canLeaveTab ?? true))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Finish the current request or resolve the pending retry before switching tabs.',
          ),
        ),
      );
      return;
    }
    setState(() {
      _tab = value;
      if (value == 1) _diaryMounted = true;
      if (value == 2) _workoutMounted = true;
      if (value == 3) _progressMounted = true;
    });
    if (value == 0) _load();
    if (value == 3) {
      if (_showWellness) {
        _loadWellness();
      } else {
        _progressKey.currentState?.refresh();
      }
    }
  }

  void _openDiary() => _selectTab(1);

  Future<void> _openPrivacy() async {
    if (_locked) return;
    setState(() => _opening = true);
    try {
      final deleted = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => PrivacyScreen(session: widget.session),
        ),
      );
      if (deleted != null && mounted)
        await widget.accessLost(
          deleted == 'UNKNOWN'
              ? 'Deletion result unknown. Contact the operator to check status.'
              : 'Fitness data deleted. Account identity cleanup is pending.',
        );
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _signOut() async {
    if (_locked) return;
    setState(() {
      _opening = true;
      _day = null;
    });
    try {
      await widget.signOut();
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  String _fmt(double n) =>
      n.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  Widget _metric(
    BuildContext context,
    String title,
    String value,
    IconData icon,
  ) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary),
        const SizedBox(height: 8),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        Text(title, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );

  List<Widget> _today(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final day = _day;
    return [
      SectionTitle('Your day, your pace.', subtitle: widget.goal),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.restaurant_outlined, color: scheme.primary),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Today’s nutrition',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh nutrition',
                  onPressed: _locked ? null : _load,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (_busy) const LinearProgressIndicator(),
            if (_error.isNotEmpty) Notice(_error),
            if (day != null) ...[
              Text(day.date, style: Theme.of(context).textTheme.bodySmall),
              TweenAnimationBuilder<double>(
                tween: Tween(end: day.totals.kcal),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 280),
                builder: (context, n, _) => Text(
                  '${_fmt(n)} kcal',
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: scheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text('${day.entries.length} food entries logged'),
              const SizedBox(height: 20),
              Row(
                children: [
                  _metric(
                    context,
                    'Protein',
                    '${_fmt(day.totals.protein)} g',
                    Icons.egg_outlined,
                  ),
                  _metric(
                    context,
                    'Carbs',
                    '${_fmt(day.totals.carbs)} g',
                    Icons.grain,
                  ),
                  _metric(
                    context,
                    'Fat',
                    '${_fmt(day.totals.fat)} g',
                    Icons.water_drop_outlined,
                  ),
                ],
              ),
            ] else if (!_busy && _error.isEmpty)
              const Text('No nutrition summary loaded.'),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _locked ? null : _openDiary,
              icon: const Icon(Icons.add),
              label: const Text('Log food'),
            ),
          ],
        ),
      ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your weekly rhythm',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            _week(context),
            const SizedBox(height: 12),
            Text(
              '${widget.days.length} preferred days · ${widget.duration} min per session',
            ),
            const Notice('Open Workout to view your generated weekly plan.'),
            OutlinedButton(
              onPressed: _locked ? null : () => _selectTab(2),
              child: const Text('View workout plan'),
            ),
          ],
        ),
      ),
      WellnessPanel(
        history: _wellness,
        date: diaryDate(accountToday(widget.timeZone)),
        busy: _locked,
        error: _wellnessError,
        onRefresh: () => _loadWellness(),
        onSave: _saveWellness,
        activity: _activityDate == diaryDate(accountToday(widget.timeZone))
            ? _activity
            : null,
        onActivity: _readActivity,
        activityMessage: _activityMessage,
      ),
    ];
  }

  Widget _week(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [
      for (var i = 0; i < 7; i++)
        Chip(
          label: Text(['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][i]),
          avatar: Icon(
            widget.days.contains(i) ? Icons.check : Icons.remove,
            size: 16,
          ),
          backgroundColor: widget.days.contains(i)
              ? Theme.of(context).colorScheme.secondaryContainer
              : null,
        ),
    ],
  );
  List<Widget> _content(BuildContext context, int tab) => switch (tab) {
    4 => [
      const SectionTitle(
        'Make it yours',
        subtitle: 'Manage your personal account',
      ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.goal),
            Text('Time zone: ${widget.timeZone}'),
            Text(widget.equipment),
            Text('${widget.days.length} days · ${widget.duration} min'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _locked ? null : widget.editPreferences,
              child: const Text('Edit fitness preferences'),
            ),
          ],
        ),
      ),
      if (widget.onThemeChanged != null)
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Appearance'),
              Wrap(
                spacing: 8,
                children: [
                  for (final mode in ThemeMode.values)
                    OutlinedButton(
                      onPressed: () => widget.onThemeChanged!(mode),
                      child: Text(mode.name),
                    ),
                ],
              ),
            ],
          ),
        ),
      OutlinedButton.icon(
        onPressed: _locked ? null : _openPrivacy,
        icon: const Icon(Icons.privacy_tip_outlined),
        label: const Text('Privacy & data'),
      ),
      OutlinedButton.icon(
        onPressed: _locked
            ? null
            : () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) => ReminderScreen(
                    zone: widget.timeZone,
                    preferredDays: widget.days,
                  ),
                ),
              ),
        icon: const Icon(Icons.notifications_outlined),
        label: const Text('Reminders'),
      ),
      OutlinedButton(
        onPressed: _locked ? null : _signOut,
        child: const Text('Sign out'),
      ),
    ],
    _ => _today(context),
  };
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Scaffold(
      appBar: AppBar(
        title: Text(
          [
            'Formivaro',
            'Nutrition diary',
            'Workout',
            'Progress',
            'Profile',
          ][_tab],
        ),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: IndexedStack(
          index: _tab,
          children: [
            for (var index = 0; index < 5; index++)
              TickerMode(
                enabled: index == _tab,
                child: PrimaryScrollController.none(
                  child: index == 1
                      ? (_diaryMounted
                            ? NutritionScreen(
                                key: _diaryKey,
                                session: widget.session,
                                timeZone: widget.timeZone,
                                embedded: true,
                                apiOverride: _api,
                                onAccessLost: widget.accessLost,
                              )
                            : const SizedBox.shrink())
                      : index == 2
                      ? (_workoutMounted
                            ? WorkoutScreen(
                                key: _workoutKey,
                                api: _workoutApi,
                                zone: widget.timeZone,
                                onAccessLost: widget.accessLost,
                              )
                            : const SizedBox.shrink())
                      : index == 3
                      ? (_progressMounted
                            ? Column(
                                children: [
                                  Wrap(
                                    spacing: 8,
                                    children: [
                                      ChoiceChip(
                                        label: const Text('Workout history'),
                                        selected: !_showWellness,
                                        onSelected: _locked
                                            ? null
                                            : (_) => _toggleProgress(false),
                                      ),
                                      ChoiceChip(
                                        label: const Text('Wellness'),
                                        selected: _showWellness,
                                        onSelected: _locked
                                            ? null
                                            : (_) => _toggleProgress(true),
                                      ),
                                    ],
                                  ),
                                  Expanded(
                                    child: _showWellness
                                        ? WellnessCharts(
                                            history: _wellness,
                                            days: _wellnessDays,
                                            busy: _locked,
                                            error: _wellnessError,
                                            onRange: _loadWellness,
                                          )
                                        : WorkoutScreen(
                                            key: _progressKey,
                                            api: _workoutApi,
                                            zone: widget.timeZone,
                                            onAccessLost: widget.accessLost,
                                            progress: true,
                                          ),
                                  ),
                                ],
                              )
                            : const SizedBox.shrink())
                      : PageBody(
                          key: PageStorageKey('fitness-tab-$index'),
                          children: _content(context, index),
                        ),
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Today',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_outlined),
            label: 'Nutrition',
          ),
          NavigationDestination(
            icon: Icon(Icons.fitness_center),
            label: 'Workout',
          ),
          NavigationDestination(icon: Icon(Icons.insights), label: 'Progress'),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    ),
  );
}
