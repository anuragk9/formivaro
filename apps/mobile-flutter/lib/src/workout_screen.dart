import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'account_session.dart';
import 'design.dart';
import 'nutrition_api.dart';
import 'workout_api.dart';
import 'exercise_demo.dart';
import 'exercise_muscles.dart';
import 'strength_summary.dart';

/// Embedded destinations. Requests are serialized with the parent navigation guard.
class WorkoutScreen extends StatefulWidget {
  const WorkoutScreen({
    super.key,
    required this.api,
    required this.zone,
    required this.onAccessLost,
    this.progress = false,
  });
  final WorkoutApi api;
  final String zone;
  final Future<void> Function(String) onAccessLost;
  final bool progress;
  @override
  WorkoutScreenState createState() => WorkoutScreenState();
}

class WorkoutScreenState extends State<WorkoutScreen> {
  Map<String, dynamic>? _plan, _history;
  List<Map<String, dynamic>> _library = [];
  bool _busy = false, _libraryMode = false;
  String _error = '', _query = '', _split = 'FULL_BODY';
  String? _progressExercise;
  int _weekday = 0, _range = 7, _rest = 0;
  Timer? _timer;
  String? _pendingId;
  Map<String, Object>? _pending;
  List<Map<String, dynamic>>? _guide;
  int _guideIndex = 0, _guideSets = 0, _pendingRest = 0;
  bool _pendingGuided = false;
  String? _guideDate;
  bool get _guideActive => _guide != null;

  bool get canLeaveTab => !_busy;
  @override
  void initState() {
    super.initState();
    _weekday = accountToday(widget.zone).weekday - 1;
    refresh();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() task) async {
    if (!mounted || _busy) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await task();
    } on AccountFailure catch (e) {
      if (mounted) await widget.onAccessLost(e.message);
    } on NutritionFailure catch (e) {
      if (mounted) {
        if (e.blocked) {
          await widget.onAccessLost(e.message);
        } else {
          setState(() => _error = e.message);
        }
      }
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Could not load or save workout data. Try again.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> refresh() => _run(() async {
    if (widget.progress) {
      final h = await widget.api.history(days: _range);
      if (mounted) setState(() => _history = h);
    } else {
      final p = await widget.api.plan(split: _split);
      final l = await widget.api.exercises();
      if (mounted)
        setState(() {
          _plan = p;
          _library = l;
        });
    }
  });
  void _startRest(int seconds) {
    _timer?.cancel();
    setState(() => _rest = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _rest <= 1) {
        t.cancel();
        if (mounted) setState(() => _rest = 0);
      } else {
        setState(() => _rest--);
      }
    });
  }

  Future<void> _log(
    Map<String, dynamic> exercise,
    int target,
    int rest, {
    bool guided = false,
  }) async {
    if (_busy || _pending != null) return;
    if (guided && _guideDate != diaryDate(accountToday(widget.zone))) {
      setState(
        () =>
            _error = 'The date changed. End this guide and start today’s plan.',
      );
      return;
    }
    final input = await showDialog<Map<String, Object>>(
      context: context,
      builder: (_) =>
          _SetDialog(exercise: exercise, target: target, api: widget.api),
    );
    if (!mounted || input == null) return;
    if (guided && _guideDate != diaryDate(accountToday(widget.zone))) {
      setState(
        () =>
            _error = 'The date changed. End this guide and start today’s plan.',
      );
      return;
    }
    setState(() {
      _pendingGuided = guided;
      _pendingRest = rest;
      _pendingId = newNutritionId();
      _pending = {
        ...input,
        'exerciseId': exercise['id'] as String,
        'date': diaryDate(accountToday(widget.zone)),
      };
    });
    await _savePending();
  }

  Future<void> _savePending() async {
    if (_pending == null) return;
    await _run(() async {
      await widget.api.save(_pendingId!, _pending!);
      if (!mounted) return;
      final rest = _pendingRest;
      setState(() {
        _pending = null;
        _pendingId = null;
        if (_pendingGuided && _guide != null && _guideIndex < _guide!.length) {
          _guideSets++;
          if (_guideSets >= (_guide![_guideIndex]['sets'] as int)) {
            _guideIndex++;
            _guideSets = 0;
          }
        }
        _pendingGuided = false;
        _pendingRest = 0;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Set saved.')));
      if (rest > 0 && (!_guideActive || _guideIndex < _guide!.length))
        _startRest(rest);
    });
  }

  Future<void> _remove(String id) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this set?'),
        content: const Text('This permanently removes the logged set.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await _run(() async {
      await widget.api.remove(id);
      final h = await widget.api.history(days: _range);
      if (mounted) setState(() => _history = h);
    });
  }

  Widget _exercise(
    Map<String, dynamic> e, {
    int? sets,
    int? reps,
    int rest = 90,
  }) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          e['name'] as String,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text('${e['muscle']} · ${e['equipment']}'),
        if (exerciseTargets.containsKey(e['id']))
          Text(
            'Primary: ${exerciseTargets[e['id']]!.$1}',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        const SizedBox(height: 8),
        if (sets != null) Text('$sets set(s) × $reps reps · $rest sec rest'),
        Text(e['instructions'] as String),
        const SizedBox(height: 10),
        if (exerciseTargets.containsKey(e['id']))
          TextButton.icon(
            onPressed: () => _demo(e),
            icon: const Icon(Icons.play_circle_outline),
            label: Text(
              animatedExercises.contains(e['id'])
                  ? 'Movement demonstration'
                  : 'Muscles & instructions',
            ),
          ),
        OutlinedButton.icon(
          onPressed: _busy || _pending != null
              ? null
              : () => _log(e, reps ?? 8, rest),
          icon: const Icon(Icons.add),
          label: const Text('Log completed set today'),
        ),
      ],
    ),
  );
  void _demo(Map<String, dynamic> e) {
    showDialog<void>(
      context: context,
      builder: (_) => ExerciseDemo(
        id: e['id'] as String,
        name: e['name'] as String,
        instructions: e['instructions'] as String,
      ),
    );
  }

  void _startGuide(List<Map<String, dynamic>> rx) {
    if (_busy || _pending != null || rx.isEmpty) return;
    _timer?.cancel();
    setState(() {
      _guide = List.of(rx);
      _guideIndex = 0;
      _guideSets = 0;
      _rest = 0;
      _guideDate = diaryDate(accountToday(widget.zone));
    });
  }

  Future<void> _endGuide() async {
    if (_busy || _pending != null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('End guided workout?'),
        content: const Text(
          'Confirmed sets are already saved in Progress. Unfinished sets will not be logged.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Continue'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('End guide'),
          ),
        ],
      ),
    );
    if (mounted && ok == true) {
      _timer?.cancel();
      setState(() {
        _guide = null;
        _rest = 0;
      });
    }
  }

  Widget _guidePanel() {
    final guide = _guide!;
    final done = _guideIndex >= guide.length;
    final rx = done ? <String, dynamic>{} : guide[_guideIndex];
    final e = done
        ? <String, dynamic>{}
        : rx['exercise'] as Map<String, dynamic>;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Guided workout'),
          Text(_guideDate ?? ''),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: _guideIndex / guide.length),
          const SizedBox(height: 8),
          if (done)
            const Text('Guide finished. Confirmed sets are saved in Progress.')
          else ...[
            Text(
              'Exercise ${_guideIndex + 1} of ${guide.length} · Set ${_guideSets + 1} of ${rx['sets']}',
            ),
            Text(
              e['name'] as String,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text('${rx['reps']} suggested reps · adjust to comfortable effort'),
            Text(e['instructions'] as String),
            if (exerciseTargets.containsKey(e['id']))
              TextButton.icon(
                onPressed: () => _demo(e),
                icon: const Icon(Icons.play_circle_outline),
                label: Text(
                  animatedExercises.contains(e['id'])
                      ? 'Movement demonstration'
                      : 'Muscles & instructions',
                ),
              ),
            FilledButton(
              onPressed: _busy || _pending != null || _rest > 0
                  ? null
                  : () => _log(
                      e,
                      rx['reps'] as int,
                      rx['restSeconds'] as int,
                      guided: true,
                    ),
              child: const Text('Log completed set'),
            ),
            TextButton(
              onPressed: _busy || _pending != null
                  ? null
                  : () {
                      _timer?.cancel();
                      setState(() {
                        _guideIndex++;
                        _guideSets = 0;
                        _rest = 0;
                      });
                    },
              child: const Text('Skip exercise'),
            ),
          ],
          const Notice(
            'This guide is temporary. Only confirmed sets survive an app restart. Rest longer or end early if needed.',
          ),
          OutlinedButton(
            onPressed: _busy || _pending != null ? null : _endGuide,
            child: Text(done ? 'Close guide' : 'End guide'),
          ),
        ],
      ),
    );
  }

  List<Widget> _workout() {
    final p = _plan;
    return [
      const SectionTitle(
        'Your workout space',
        subtitle: 'Your preferences, a flexible starter plan',
      ),
      if (!_guideActive)
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() => _libraryMode = false),
                child: const Text('Weekly plan'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton(
                onPressed: () => setState(() => _libraryMode = true),
                child: const Text('Exercise library'),
              ),
            ),
          ],
        ),
      if (_pending != null)
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Notice(
                'Set has not been confirmed. Retry with the same ID to avoid duplicates. Check Progress before abandoning a retry.',
              ),
              FilledButton(
                onPressed: _busy ? null : () => _savePending(),
                child: const Text('Retry set'),
              ),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _pending = null;
                        _pendingId = null;
                        _pendingGuided = false;
                        _pendingRest = 0;
                      }),
                child: const Text('Discard retry (check history first)'),
              ),
            ],
          ),
        ),
      if (_rest > 0)
        Panel(
          child: Row(
            children: [
              Expanded(child: Text('Rest timer: $_rest s')),
              TextButton(
                onPressed: () {
                  _timer?.cancel();
                  setState(() => _rest = 0);
                },
                child: const Text('Skip'),
              ),
            ],
          ),
        ),
      if (_guideActive)
        _guidePanel()
      else if (_libraryMode) ...[
        TextField(
          onChanged: (v) => setState(() => _query = v.toLowerCase().trim()),
          decoration: const InputDecoration(
            labelText: 'Search exercise or muscle',
          ),
        ),
        for (final e in _library.where(
          (e) =>
              '${e['name']} ${e['muscle']} ${e['equipment']} ${exerciseTargets[e['id']]?.$1 ?? ''} ${exerciseTargets[e['id']]?.$2 ?? ''}'
                  .toLowerCase()
                  .contains(_query),
        ))
          _exercise(e),
        if (_library.isEmpty && !_busy)
          const Notice('Exercise library not loaded.'),
      ] else ...[
        if (p != null)
          Text('${p['goal']} · ${p['experience']} · ${p['equipment']}'),
        const Text('Workout programme (this session)'),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final choice in const {
              'FULL_BODY': 'Full body',
              'UPPER_LOWER': 'Upper / Lower',
              'PUSH_PULL_LEGS': 'Push / Pull / Legs',
            }.entries)
              ChoiceChip(
                label: Text(choice.value),
                selected: _split == choice.key,
                onSelected: _busy || _pending != null
                    ? null
                    : (_) {
                        if (_split == choice.key) return;
                        setState(() {
                          _split = choice.key;
                          _plan = null;
                        });
                        refresh();
                      },
              ),
          ],
        ),
        const Text(
          'Gym splits require suitable experience and enough recovery days. The server may use Full body instead.',
        ),
        if (p != null) ...[
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              for (int i = 0; i < 7; i++)
                ChoiceChip(
                  label: Text(
                    ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][i],
                  ),
                  selected: _weekday == i,
                  onSelected: (_) => setState(() => _weekday = i),
                ),
            ],
          ),
          for (final d
              in (p['days'] as List).cast<Map<String, dynamic>>().where(
                (d) => d['weekday'] == _weekday,
              )) ...[
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${d['type']} · ${d['availableMinutes']} min available'),
                  Text(d['guidance'] as String),
                  const SizedBox(height: 8),
                  const Notice(
                    'Log only sets actually completed today, even when browsing another plan day.',
                  ),
                ],
              ),
            ),
            if (_weekday == accountToday(widget.zone).weekday - 1 &&
                (d['exercises'] as List).isNotEmpty)
              FilledButton.icon(
                onPressed: _busy || _pending != null
                    ? null
                    : () => _startGuide(
                        (d['exercises'] as List).cast<Map<String, dynamic>>(),
                      ),
                icon: const Icon(Icons.play_arrow),
                label: const Text('Start guided workout'),
              ),
            for (final rx
                in (d['exercises'] as List).cast<Map<String, dynamic>>())
              _exercise(
                rx['exercise'] as Map<String, dynamic>,
                sets: rx['sets'] as int,
                reps: rx['reps'] as int,
                rest: rx['restSeconds'] as int,
              ),
          ],
          Notice(p['note'] as String),
        ],
      ],
      if (p == null && !_busy)
        const Notice('No workout plan loaded. Refresh to try again.'),
    ];
  }

  List<Widget> _progress() {
    final h = _history;
    final rows = (h?['sets'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final summaries = summarizeStrength(rows);
    final matches = summaries.where((x) => x.id == _progressExercise);
    final selected = matches.isNotEmpty
        ? matches.first
        : (summaries.isNotEmpty ? summaries.first : null);
    final counts = <String, int>{};
    for (final row in rows) {
      final date = row['date'] as String;
      counts.update(date, (v) => v + 1, ifAbsent: () => 1);
    }
    return [
      const SectionTitle(
        'Your progress',
        subtitle: 'Actual logged workout sets',
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final n in [7, 30])
            ChoiceChip(
              label: Text('$n days'),
              selected: _range == n,
              onSelected: _busy
                  ? null
                  : (_) {
                      setState(() {
                        _range = n;
                        _history = null;
                      });
                      refresh();
                    },
            ),
        ],
      ),
      if (h != null) ...[
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${h['from']} – ${h['to']}'),
              const SizedBox(height: 8),
              Text(
                '${rows.length} sets · ${counts.length} logged days',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              for (final date in counts.keys)
                Row(
                  children: [
                    Expanded(child: Text(date)),
                    Text('${counts[date]} sets'),
                  ],
                ),
              if (rows.isEmpty) const Text('No sets logged in this period.'),
            ],
          ),
        ),
        if (selected != null)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Exercise strength · $_range days',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    for (final item in summaries)
                      ChoiceChip(
                        label: Text(item.name),
                        selected: item.id == selected.id,
                        onSelected: (_) =>
                            setState(() => _progressExercise = item.id),
                      ),
                  ],
                ),
                Text(
                  'Heaviest logged external load: ${selected.maxKg.toStringAsFixed(2)} kg',
                ),
                Text('Most reps at that load: ${selected.repsAtMax}'),
                Text(
                  '${selected.sets} sets · ${selected.totalReps} total reps',
                ),
                if (selected.maxKg > 0) ...[
                  const Text('Daily heaviest logged load'),
                  for (final point in selected.dailyMax.entries)
                    Row(
                      children: [
                        SizedBox(width: 92, child: Text(point.key)),
                        Expanded(
                          child: LinearProgressIndicator(
                            value: point.value / selected.maxKg,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text('${point.value.toStringAsFixed(1)} kg'),
                      ],
                    ),
                ],
                const Notice(
                  'Period-specific records, not an estimated one-rep max. Compare the same exercise and equipment only. Machine loads differ; no automatic load increase is recommended.',
                ),
              ],
            ),
          ),
        for (final row in rows)
          Panel(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(row['exerciseName'] as String),
                      Text(
                        '${row['date']} · ${row['reps']} reps · ${row['weightKg']} kg external load',
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove set',
                  onPressed: _busy ? null : () => _remove(row['id'] as String),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
      ],
      if (h == null && !_busy) const Notice('No workout history loaded.'),
    ];
  }

  @override
  Widget build(BuildContext context) => PageBody(
    children: [
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          onPressed: _busy ? null : refresh,
          icon: const Icon(Icons.refresh),
          label: const Text('Refresh'),
        ),
      ),
      if (_busy) const LinearProgressIndicator(),
      if (_error.isNotEmpty) Notice(_error),
      if (widget.progress) ..._progress() else ..._workout(),
    ],
  );
}

class _SetDialog extends StatefulWidget {
  const _SetDialog({
    required this.exercise,
    required this.target,
    required this.api,
  });
  final WorkoutApi api;
  final Map<String, dynamic> exercise;
  final int target;
  @override
  State<_SetDialog> createState() => _SetDialogState();
}

class _SetDialogState extends State<_SetDialog> {
  late final _reps = TextEditingController(text: '${widget.target}');
  final _kg = TextEditingController(text: '0');
  String? _error;
  Future<Map<String, dynamic>?>? _recent;
  Future<Map<String, dynamic>?> _loadRecent() async {
    final history = await widget.api.history(days: 30);
    final matching = (history['sets'] as List)
        .cast<Map<String, dynamic>>()
        .where((r) => r['exerciseId'] == widget.exercise['id']);
    return matching.isEmpty ? null : matching.first;
  }

  bool get weighted {
    final equipment = (widget.exercise['equipment'] as String).toLowerCase();
    return equipment.contains('dumbbell') ||
        equipment.contains('barbell') ||
        equipment.contains('machine');
  }

  @override
  void dispose() {
    _reps.dispose();
    _kg.dispose();
    super.dispose();
  }

  void _submit() {
    final reps = int.tryParse(_reps.text.trim());
    final kg = weighted ? double.tryParse(_kg.text.trim()) : 0.0;
    if (reps == null ||
        reps < 1 ||
        reps > 100 ||
        kg == null ||
        !kg.isFinite ||
        kg < 0 ||
        kg > 500 ||
        (weighted && !RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(_kg.text.trim()))) {
      setState(
        () => _error = 'Enter 1–100 reps and 0–500 kg (up to 2 decimals).',
      );
      return;
    }
    Navigator.pop(context, <String, Object>{'reps': reps, 'weightKg': kg});
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.exercise['name'] as String),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(
            onPressed: () => setState(() => _recent = _loadRecent()),
            child: const Text('Show last logged set (30 days)'),
          ),
          if (_recent != null)
            FutureBuilder<Map<String, dynamic>?>(
              future: _recent,
              builder: (_, snapshot) {
                if (snapshot.connectionState != ConnectionState.done)
                  return const LinearProgressIndicator();
                if (snapshot.hasError)
                  return const Text('Recent set unavailable.');
                final row = snapshot.data;
                return Text(
                  row == null
                      ? 'No recent set for this exercise.'
                      : 'Last logged: ${row['date']} · ${row['reps']} reps · ${row['weightKg']} kg',
                );
              },
            ),
          TextField(
            controller: _reps,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Completed reps'),
          ),
          if (weighted)
            TextField(
              controller: _kg,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Total external load / selected machine load (kg)',
              ),
            ),
          if (_error != null) Text(_error!),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: _submit, child: const Text('Save set')),
    ],
  );
}
