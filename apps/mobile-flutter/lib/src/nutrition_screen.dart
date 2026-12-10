import 'meal_recovery.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'account_session.dart';
import 'design.dart';
import 'nutrition_api.dart';
import 'meal_template_review.dart';

String _number(double value) =>
    value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

class NutritionScreen extends StatefulWidget {
  const NutritionScreen({
    super.key,
    required this.session,
    required this.timeZone,
    this.embedded = false,
    this.onAccessLost,
    this.apiOverride,
  }) : assert(!embedded || onAccessLost != null);
  final AccountSession session;
  final String timeZone;
  final bool embedded;
  final Future<void> Function(String)? onAccessLost;
  final NutritionApi? apiOverride;
  @override
  NutritionScreenState createState() => NutritionScreenState();
}

class NutritionScreenState extends State<NutritionScreen> {
  late final http.Client? _client = widget.apiOverride == null
      ? http.Client()
      : null;
  late final _api =
      widget.apiOverride ??
      NutritionApi(client: _client!, token: widget.session.accessToken);

  // Preserve pending operations rather than losing the original retry ID.
  bool get canLeaveTab => !_busy && _pending == null;
  late DateTime _date;
  NutritionDay? _day;
  List<PhotoSuggestion> _suggestions = [];
  bool _busy = false, _blocked = false, _sessionEnded = false;
  String _error = '';
  Future<void> Function()? _pending;

  final _mealRecovery = MealRecovery();
  bool get _durableMealEnabled =>
      widget.apiOverride == null && widget.session.remembered;
  Future<String> _recoveryOwner() async =>
      mealRecoveryOwner(await widget.session.accessToken());
  Future<void> _recoverMeal() async {
    if (_busy || _blocked || _pending != null || !_durableMealEnabled) return;
    PendingMeal? found;
    await _run(() async {
      found = await _mealRecovery.read(await _recoveryOwner());
      if (found == null) _error = 'No pending meal on this device.';
    });
    final meal = found;
    if (!mounted || meal == null || _blocked) return;
    final action = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Recover pending food entry?'),
        content: Text(
          '${meal.data['date']} · ${meal.data['meal']} · ${meal.data['grams']} g. The server may already have saved it. Retry uses the exact original ID; discard does not undo a server write.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Later'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, 'discard'),
            child: const Text('Discard local retry'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, 'retry'),
            child: const Text('Retry entry'),
          ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'discard') {
      await _run(() async {
        await _mealRecovery.remove(meal);
      });
      if (mounted && !_blocked && _error.isEmpty) await _load();
    } else if (action == 'retry') {
      await _write(() => _sendRecoveredMeal(meal));
    }
  }

  Future<void> _sendRecoveredMeal(PendingMeal meal) async {
    if (await _recoveryOwner() != meal.owner)
      throw const NutritionFailure(
        'Pending meal belongs to a different account.',
        status: 409,
      );
    await _api.saveEntry(meal.id, meal.data);
    await _mealRecovery.remove(meal);
  }

  Future<void> _addWithRecovery(String id, Map<String, Object?> data) async {
    if (!_durableMealEnabled) {
      await _write(() async {
        await _api.saveEntry(id, data);
      });
      return;
    }
    PendingMeal? prepared;
    await _run(() async {
      final owner = await _recoveryOwner();
      if (await _mealRecovery.read(owner) != null) {
        _error =
            'Resolve the saved pending meal before adding another. Use Recover pending food entry.';
        return;
      }
      final meal = PendingMeal(owner, id, data);
      await _mealRecovery.reserve(meal);
      prepared = meal;
    });
    final meal = prepared;
    if (mounted && meal != null && !_blocked)
      await _write(() => _sendRecoveredMeal(meal));
  }

  DateTime get _today => accountToday(widget.timeZone);
  @override
  void initState() {
    super.initState();
    try {
      _date = _today;
      _load();
    } catch (_) {
      _date = DateTime.now().toUtc();
      _blocked = true;
      _error = 'Unsupported account time zone. Contact support.';
    }
  }

  @override
  void dispose() {
    _client?.close();
    super.dispose();
  }

  Future<void> _run(
    Future<void> Function() work, {
    bool mutation = false,
  }) async {
    if (_busy || _blocked) return;
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      await work();
      if (mutation) _pending = null;
    } on AccountFailure catch (e) {
      _blocked = true;
      _sessionEnded = true;
      _day = null;
      _pending = null;
      _error = e.message;
    } on NutritionFailure catch (e) {
      _error = e.message;
      if (e.blocked) {
        _blocked = true;
        _sessionEnded = e.status == 401;
        _day = null;
        _pending = null;
      } else if (mutation && !e.uncertain) {
        _pending = null;
        _day = null;
      }
    } catch (_) {
      _error = 'Could not complete the request. Retry or refresh.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted && _blocked && widget.embedded) {
      await widget.onAccessLost!(_error);
    }
  }

  Future<void> _fetch() async {
    final result = await _api.day(diaryDate(_date));
    if (mounted) setState(() => _day = result);
  }

  Future<void> _load() => _run(() async {
    _day = null;
    await _fetch();
  });
  Future<void> _changeDate(DateTime d) async {
    if (_busy || _blocked || _pending != null) return;
    setState(() {
      _date = DateTime.utc(d.year, d.month, d.day);
      _day = null;
      _suggestions = [];
    });
    await _load();
  }

  Future<void> _pickDate() async {
    final today = _today;
    final first = earliestDiaryDate(today);
    final initial = _date.isBefore(first)
        ? first
        : (_date.isAfter(today) ? today : _date);
    final d = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: today,
    );
    if (d != null && mounted) await _changeDate(d);
  }

  Future<void> _write(Future<void> Function() operation) async {
    setState(() => _pending = operation);
    await _retry();
  }

  Future<void> _retry() async {
    final op = _pending;
    if (op == null) return;
    // Keep exactly the same UUID, version and request body on uncertain retries.
    await _run(op, mutation: true);
    if (mounted && !_blocked && _pending == null && _error.isEmpty)
      await _load();
  }

  Future<void> _discardPending() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Stop retrying?'),
        content: const Text(
          'The server may already have saved this change. Refresh the diary and check before adding it again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Keep retrying'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Refresh instead'),
          ),
        ],
      ),
    );
    if (yes == true && mounted) {
      setState(() => _pending = null);
      await _load();
    }
  }

  Future<void> _scan() async {
    if (!_enabled) return;
    await _run(() async {
      if (!await _api.photoEnabled())
        throw const NutritionFailure(
          'Photo scanner is disabled. You can still log foods manually.',
        );
      if (!mounted) return;
      final source = await showDialog<ImageSource>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Scan a meal (beta)'),
          content: const Text(
            'Your selected food photo will be sent to Google Gemini for recognition. Use only meal images without faces or private details. Free-tier content may be used to improve Google products. Portions are estimates; nothing is saved until you confirm.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, ImageSource.gallery),
              child: const Text('Agree & gallery'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(c, ImageSource.camera),
              child: const Text('Agree & camera'),
            ),
          ],
        ),
      );
      if (source == null || !mounted) return;
      final photo = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 75,
        requestFullMetadata: false,
      );
      if (photo == null || !mounted) return;
      if (await photo.length() > 1000000)
        throw const NutritionFailure('Choose a JPEG or PNG photo under 1 MB.');
      final bytes = await photo.readAsBytes();
      if (!mounted) return;
      final confirm = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Send this meal photo?'),
          content: Image.memory(
            bytes,
            fit: BoxFit.contain,
            height: 220,
            errorBuilder: (_, _, _) =>
                const Text('Preview unavailable. Use a JPEG or PNG.'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Analyze photo'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
      final results = await _api.scanPhoto(bytes);
      if (mounted)
        setState(() {
          _suggestions = results;
          if (results.isEmpty)
            _error =
                'No clear foods recognized. Try another photo or log manually.';
        });
    });
  }

  Future<void> _add(String meal, {PhotoSuggestion? suggestion}) async {
    final picked = await showDialog<_FoodSelection>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _FoodPicker(api: _api, initialQuery: suggestion?.name),
    );
    if (!mounted || picked == null) return;
    if (picked.failure != null) {
      await _run(() async {
        throw picked.failure!;
      });
      return;
    }
    final food = picked.food!;
    final input = await showDialog<_Portion>(
      context: context,
      builder: (_) => _PortionDialog(
        name: food.name,
        meal: meal,
        food: food,
        initialGrams: suggestion?.grams ?? picked.servingGrams ?? 100,
        requireExplicitGrams: suggestion != null && suggestion.grams == null,
      ),
    );
    if (!mounted || input == null) return;
    final id = newNutritionId();
    final data = <String, Object?>{
      'foodId': food.id,
      'date': diaryDate(_date),
      'meal': input.meal,
      'grams': input.grams,
      'expectedVersion': null,
    };
    // Remove the suggestion once a write is initiated; uncertain writes retain their exact retry ID.
    if (suggestion != null) setState(() => _suggestions.remove(suggestion));
    await _addWithRecovery(id, data);
  }

  Future<void> _editGoal() async {
    final day = _day;
    if (day == null || !_enabled) return;
    final input = await showDialog<int>(
      context: context,
      builder: (_) => _GoalDialog(current: day.goalKcal),
    );
    if (!mounted || input == null) return;
    await _write(
      () => _api.setGoal(input == 0 ? null : input, day.goalVersion),
    );
  }

  Future<void> _buildMeal(String meal) async {
    final date = diaryDate(_date);
    final rows = <Map<String, Object?>>[];
    final labels = <String>[];
    while (mounted && rows.length < 20) {
      final picked = await showDialog<_FoodSelection>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _FoodPicker(api: _api),
      );
      if (!mounted) return;
      if (picked?.failure != null) {
        await _run(() async {
          throw picked!.failure!;
        });
        return;
      }
      if (picked != null && picked.food != null) {
        final food = picked.food!;
        final input = await showDialog<_Portion>(
          context: context,
          builder: (_) => _PortionDialog(
            name: food.name,
            meal: meal,
            food: food,
            initialGrams: picked.servingGrams ?? 100,
          ),
        );
        if (!mounted) return;
        if (input != null) {
          rows.add({
            'id': newNutritionId(),
            'entry': {
              'foodId': food.id,
              'date': date,
              'meal': input.meal,
              'grams': input.grams,
              'expectedVersion': null,
            },
          });
          labels.add(
            '${food.name} · ${_number(input.grams)} g · ${mealNames[input.meal]}',
          );
        }
      }
      if (rows.isEmpty) return;
      final action = await showDialog<String>(
        context: context,
        barrierDismissible: false,
        builder: (c) => AlertDialog(
          title: Text('Review ${rows.length} food(s)'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final label in labels) ListTile(title: Text(label)),
                const Notice(
                  'All listed portions will be saved together. Cancel to discard this draft.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, 'cancel'),
              child: const Text('Cancel'),
            ),
            if (rows.length < 20)
              TextButton(
                onPressed: () => Navigator.pop(c, 'more'),
                child: const Text('Add another'),
              ),
            FilledButton(
              onPressed: () => Navigator.pop(c, 'save'),
              child: const Text('Save all'),
            ),
          ],
        ),
      );
      if (!mounted || action == null || action == 'cancel') return;
      if (action == 'save') {
        await _write(() => _api.batch(rows));
        return;
      }
    }
  }

  Future<void> _saveMealTemplate(String meal) async {
    final entries = _day?.entries.where((e) => e.meal == meal).toList() ?? [];
    if (!_enabled || entries.isEmpty || entries.length > 20) return;
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _TemplateNameDialog(),
    );
    if (!mounted || name == null) return;
    final id = newNutritionId();
    final items = entries
        .map((e) => <String, Object?>{'foodId': e.foodId, 'grams': e.grams})
        .toList();
    await _write(() => _api.saveTemplate(id, name, items));
    if (mounted && _error.isEmpty && _pending == null && !_blocked)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Meal template saved.')));
  }

  Future<void> _manageMeals() async {
    while (mounted && _enabled) {
      List<MealTemplate>? templates;
      await _run(() async {
        templates = await _api.templates();
      });
      if (!mounted || templates == null || !_enabled) return;
      final available = templates!;
      final action = await showDialog<({String action, MealTemplate? template})>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('My meals'),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton.icon(
                    onPressed: () =>
                        Navigator.pop(c, (action: 'create', template: null)),
                    icon: const Icon(Icons.add),
                    label: const Text('Create saved meal'),
                  ),
                  const SizedBox(height: 12),
                  if (available.isEmpty)
                    const Notice(
                      'No saved meals yet. Create one without logging calories, or save a meal from your diary.',
                    ),
                  for (final t in available) ...[
                    ListTile(
                      title: Text(t.name),
                      subtitle: Text(
                        '${t.items.length} foods · ${_number(t.items.fold<double>(0, (sum, i) => sum + i.grams))} g',
                      ),
                      onTap: () =>
                          Navigator.pop(c, (action: 'log', template: t)),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Manage ${t.name}',
                        onSelected: (action) =>
                            Navigator.pop(c, (action: action, template: t)),
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'log',
                            child: Text('Review and log'),
                          ),
                          PopupMenuItem(
                            value: 'copy',
                            child: Text('Create editable copy'),
                          ),
                          PopupMenuItem(
                            value: 'remove',
                            child: Text('Delete template'),
                          ),
                        ],
                      ),
                    ),
                    const Divider(),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Close'),
            ),
          ],
        ),
      );
      if (!mounted || action == null || !_enabled) return;
      switch (action.action) {
        case 'create':
          await _createTemplate();
          break;
        case 'copy':
          await _copyTemplate(action.template!);
          break;
        case 'remove':
          await _removeTemplate(action.template!);
          break;
        case 'log':
          await _logTemplate(action.template!, 'LUNCH');
          return;
        default:
          return;
      }
      // A write with an uncertain outcome must be resolved in the diary first.
      if (!mounted || !_enabled || _error.isNotEmpty) return;
    }
  }

  Future<void> _createTemplate() async {
    final draft = <MealTemplateItem>[];
    while (mounted && _enabled && draft.length < 20) {
      final picked = await showDialog<_FoodSelection>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _FoodPicker(api: _api),
      );
      if (!mounted || !_enabled) return;
      if (picked?.failure != null) {
        await _run(() async {
          throw picked!.failure!;
        });
        return;
      }
      if (picked?.food != null) {
        final food = picked!.food!;
        final portion = await showDialog<_Portion>(
          context: context,
          builder: (_) => _PortionDialog(
            name: food.name,
            meal: 'LUNCH',
            food: food,
            initialGrams: picked.servingGrams ?? 100,
            templateMode: true,
          ),
        );
        if (!mounted || !_enabled) return;
        if (portion != null)
          draft.add(
            MealTemplateItem.fromJson({
              'foodId': food.id,
              'foodName': food.name,
              'grams': portion.grams,
            }),
          );
      }
      if (draft.isEmpty) return;
      final action = await showDialog<String>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Build saved meal'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in draft)
                  ListTile(
                    title: Text(item.foodName),
                    subtitle: Text('${_number(item.grams)} g'),
                  ),
                const Notice(
                  'This creates a reusable template, not a diary entry.',
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, 'cancel'),
              child: const Text('Cancel'),
            ),
            if (draft.length < 20)
              TextButton(
                onPressed: () => Navigator.pop(c, 'more'),
                child: const Text('Add another'),
              ),
            FilledButton(
              onPressed: () => Navigator.pop(c, 'save'),
              child: const Text('Review & save'),
            ),
          ],
        ),
      );
      if (!mounted || action == null || action == 'cancel') return;
      if (action == 'save') {
        await _saveDraft(draft);
        return;
      }
    }
  }

  Future<void> _copyTemplate(MealTemplate t) =>
      _saveDraft(t.items, name: '${t.name} copy');

  Future<void> _saveDraft(
    List<MealTemplateItem> items, {
    String name = '',
  }) async {
    final input = await showDialog<TemplateReview>(
      context: context,
      builder: (_) => TemplateReviewDialog(
        items: items,
        date: diaryDate(_date),
        initialMeal: 'LUNCH',
        saveTemplate: true,
        initialName: name,
      ),
    );
    if (!mounted || input == null || !_enabled) return;
    final id = newNutritionId();
    final body = [
      for (var i = 0; i < items.length; i++)
        <String, Object?>{'foodId': items[i].foodId, 'grams': input.grams[i]},
    ];
    await _write(() => _api.saveTemplate(id, input.name, body));
    if (mounted && _enabled && _error.isEmpty)
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Saved to My meals.')));
  }

  Future<void> _removeTemplate(MealTemplate t) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove saved meal?'),
        content: Text(
          '${t.name} will be removed from saved meals. Your diary will not change.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (mounted && yes == true && _enabled)
      await _write(() => _api.deleteTemplate(t.id));
  }

  Future<void> _logTemplate(MealTemplate t, String meal) async {
    final date = diaryDate(_date);
    final input = await showDialog<TemplateReview>(
      context: context,
      builder: (_) => TemplateReviewDialog(
        items: t.items,
        date: date,
        initialMeal: meal,
        initialName: t.name,
      ),
    );
    if (!mounted || input == null || !_enabled) return;
    final rows = templateLogRows(t.items, input.grams, date, input.meal);
    await _write(() => _api.batch(rows));
  }

  Future<void> _useTemplate(String meal) async {
    if (!_enabled) return;
    List<MealTemplate>? templates;
    await _run(() async {
      templates = await _api.templates();
    });
    if (!mounted || templates == null || _blocked) return;
    final action = await showDialog<({MealTemplate template, bool remove})>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Saved meals'),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (templates!.isEmpty)
                  const Notice(
                    'Save an existing diary meal as a template first.',
                  ),
                for (final t in templates!)
                  ListTile(
                    title: Text(t.name),
                    subtitle: Text('${t.items.length} foods'),
                    onTap: () => Navigator.pop(c, (template: t, remove: false)),
                    trailing: IconButton(
                      tooltip: 'Remove ${t.name}',
                      onPressed: () =>
                          Navigator.pop(c, (template: t, remove: true)),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Close'),
          ),
        ],
      ),
    );
    if (!mounted || action == null) return;
    final t = action.template;
    if (action.remove) {
      await _removeTemplate(t);
      return;
    }
    await _logTemplate(t, meal);
  }

  Future<void> _createFood() async {
    final data = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (_) => const _FoodForm(),
    );
    if (!mounted || data == null) return;
    final id = newNutritionId();
    await _write(() async {
      await _api.createFood(id, data);
    });
    if (mounted && _pending == null && _error.isEmpty && !_blocked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Food saved. Use Add food in any meal to log it.'),
        ),
      );
    }
  }

  Future<void> _edit(DiaryEntry e) async {
    final input = await showDialog<_Portion>(
      context: context,
      builder: (_) =>
          _PortionDialog(name: e.foodName, meal: e.meal, initialGrams: e.grams),
    );
    if (!mounted || input == null) return;
    final data = <String, Object?>{
      'foodId': e.foodId,
      'date': e.date,
      'meal': input.meal,
      'grams': input.grams,
      'expectedVersion': e.version,
    };
    await _write(() async {
      await _api.saveEntry(e.id, data);
    });
  }

  Future<void> _delete(DiaryEntry e) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this entry?'),
        content: Text(e.foodName),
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
    if (yes == true && mounted)
      await _write(() => _api.deleteEntry(e.id, e.version));
  }

  bool get _enabled => !_busy && !_blocked && _pending == null && _day != null;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final day = _day;
    final body = PageBody(
      key: const PageStorageKey('nutrition-diary'),
      children: [
        if (widget.embedded)
          Row(
            children: [
              const Expanded(
                child: SectionTitle(
                  'Fuel your day',
                  subtitle: 'Your private food diary · saved to your account',
                ),
              ),
              IconButton(
                tooltip: 'Refresh diary',
                onPressed: _busy || _blocked || _pending != null ? null : _load,
                icon: const Icon(Icons.refresh),
              ),
            ],
          )
        else
          const SectionTitle(
            'Fuel your day',
            subtitle: 'Your private food diary · saved to your account',
          ),
        if (_durableMealEnabled)
          OutlinedButton.icon(
            onPressed: _busy || _blocked || _pending != null
                ? null
                : _recoverMeal,
            icon: const Icon(Icons.sync),
            label: const Text('Recover pending food entry'),
          ),

        FilledButton.icon(
          onPressed: _enabled ? _manageMeals : null,
          icon: const Icon(Icons.bookmark_outline),
          label: const Text('My meals'),
        ),
        Panel(
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous day',
                    onPressed:
                        _busy ||
                            _blocked ||
                            _pending != null ||
                            !_date.isAfter(earliestDiaryDate(_today))
                        ? null
                        : () => _changeDate(
                            _date.subtract(const Duration(days: 1)),
                          ),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Expanded(
                    child: TextButton(
                      onPressed: _busy || _blocked || _pending != null
                          ? null
                          : _pickDate,
                      child: Text(diaryDate(_date)),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next day',
                    onPressed:
                        _busy ||
                            _blocked ||
                            _pending != null ||
                            !_date.isBefore(_today)
                        ? null
                        : () => _changeDate(_date.add(const Duration(days: 1))),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
              Text(
                'Account time zone: ${widget.timeZone}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_error.isNotEmpty)
          Semantics(liveRegion: true, child: Panel(child: Notice(_error))),
        if (_sessionEnded && !widget.embedded)
          FilledButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(true),
            child: const Text('Return to sign-in'),
          ),
        if (_pending != null)
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Notice(
                  'The result is uncertain. Retry the same operation to avoid duplicate records.',
                ),
                FilledButton(
                  onPressed: _busy ? null : _retry,
                  child: const Text('Retry same operation'),
                ),
                TextButton(
                  onPressed: _busy ? null : _discardPending,
                  child: const Text('Stop retrying and refresh'),
                ),
              ],
            ),
          ),
        if (day != null) ...[
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Logged energy'),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: day.totals.kcal),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 250),
                  builder: (context, value, _) => Text(
                    '${_number(value)} kcal',
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    Text('Protein ${_number(day.totals.protein)} g'),
                    Text('Carbs ${_number(day.totals.carbs)} g'),
                    Text('Fat ${_number(day.totals.fat)} g'),
                  ],
                ),
                const SizedBox(height: 8),
                const Notice(
                  'Estimated from saved nutrition labels and the portions you enter.',
                ),
                if (day.goalKcal != null)
                  Text(
                    'Your reference: ${day.goalKcal} kcal/day (not a recommended intake)',
                  ),
                OutlinedButton(
                  onPressed: _enabled ? _editGoal : null,
                  child: Text(
                    day.goalKcal == null
                        ? 'Set optional calorie reference'
                        : 'Edit or clear calorie reference',
                  ),
                ),
              ],
            ),
          ),
          FilledButton.icon(
            onPressed: _enabled ? _createFood : null,
            icon: const Icon(Icons.add),
            label: const Text('Create food from nutrition label'),
          ),
          OutlinedButton.icon(
            onPressed: _enabled ? _scan : null,
            icon: const Icon(Icons.camera_alt_outlined),
            label: const Text('Scan meal photo (beta)'),
          ),
          const Notice(
            'Search saved foods, Indian dishes or USDA using Add food. Photos suggest foods only; confirm the matching food and portion.',
          ),
          if (_suggestions.isNotEmpty)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Photo suggestions — review each item'),
                  const Notice(
                    'AI may be wrong about ingredients or weight. Select a catalogue food, choose the meal and confirm grams before logging.',
                  ),
                  for (final item in _suggestions)
                    ListTile(
                      title: Text(item.name),
                      subtitle: Text(
                        item.grams == null
                            ? 'Portion unknown'
                            : 'Approx. ${_number(item.grams!)} g',
                      ),
                      trailing: IconButton(
                        tooltip: 'Dismiss ${item.name}',
                        onPressed: _enabled
                            ? () => setState(() => _suggestions.remove(item))
                            : null,
                        icon: const Icon(Icons.close),
                      ),
                      onTap: _enabled
                          ? () => _add('LUNCH', suggestion: item)
                          : null,
                    ),
                ],
              ),
            ),
          for (final meal in mealNames.entries)
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          meal.value,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Add food to ${meal.value}',
                        onPressed: _enabled ? () => _add(meal.key) : null,
                        icon: const Icon(Icons.add_circle_outline),
                      ),
                    ],
                  ),
                  TextButton.icon(
                    onPressed: _enabled ? () => _buildMeal(meal.key) : null,
                    icon: const Icon(Icons.playlist_add),
                    label: const Text('Build meal (multiple foods)'),
                  ),
                  TextButton.icon(
                    onPressed: _enabled ? () => _useTemplate(meal.key) : null,
                    icon: const Icon(Icons.bookmark_outline),
                    label: const Text('Use saved meal'),
                  ),
                  if (day.entries.any((e) => e.meal == meal.key) &&
                      day.entries.where((e) => e.meal == meal.key).length <= 20)
                    TextButton.icon(
                      onPressed: _enabled
                          ? () => _saveMealTemplate(meal.key)
                          : null,
                      icon: const Icon(Icons.save_outlined),
                      label: const Text('Save as meal template'),
                    ),
                  Text(
                    '${_number(day.entries.where((e) => e.meal == meal.key).fold<double>(0, (a, e) => a + e.nutrients.kcal))} kcal',
                  ),
                  if (!day.entries.any((e) => e.meal == meal.key))
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 10),
                      child: Text('Nothing logged yet.'),
                    ),
                  for (final e in day.entries.where(
                    (e) => e.meal == meal.key,
                  )) ...[
                    const Divider(),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.foodName),
                              Text(
                                '${_number(e.grams)} g · ${_number(e.nutrients.kcal)} kcal',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Edit ${e.foodName}',
                          onPressed: _enabled ? () => _edit(e) : null,
                          icon: const Icon(Icons.edit_outlined),
                        ),
                        IconButton(
                          tooltip: 'Remove ${e.foodName}',
                          onPressed: _enabled ? () => _delete(e) : null,
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
        ] else if (!_busy && !_blocked && _pending == null)
          OutlinedButton(onPressed: _load, child: const Text('Load diary')),
      ],
    );
    // In tab mode the parent owns the only Scaffold and NavigationBar.
    if (widget.embedded) return body;
    return PopScope(
      canPop: !_busy && _pending == null && !_sessionEnded,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Nutrition diary'),
          leading: IconButton(
            tooltip: 'Back to account',
            onPressed: _busy || _pending != null
                ? null
                : () {
                    if (_sessionEnded) {
                      Navigator.of(context).pop(true);
                    } else {
                      Navigator.of(context).pop();
                    }
                  },
            icon: const Icon(Icons.arrow_back),
          ),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: _busy || _blocked || _pending != null ? null : _load,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: SafeArea(child: body),
      ),
    );
  }
}

class _FoodSelection {
  const _FoodSelection(this.food, {this.failure, this.servingGrams});
  final PersonalFood? food;
  final Exception? failure;
  final double? servingGrams;
}

class _FoodPicker extends StatefulWidget {
  const _FoodPicker({required this.api, this.initialQuery});
  final NutritionApi api;
  final String? initialQuery;
  @override
  State<_FoodPicker> createState() => _FoodPickerState();
}

class _FoodPickerState extends State<_FoodPicker> {
  final query = TextEditingController();
  List<PersonalFood> foods = [];
  Set<String> favoriteIds = {};
  Map<String, String> externalFavorites = {};
  bool externalStarsLoaded = false;
  List<PublicFoodHit> publicFoods = [];
  List<IndianFoodHit> indianFoods = [];
  bool busy = false, more = false, searched = false;
  int mode = 0;
  int page = 1;
  String error = '', activeQuery = '';
  @override
  void initState() {
    super.initState();
    if (widget.initialQuery != null) {
      mode = 1;
      query.text = widget.initialQuery!;
    }
    search();
  }

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  void changeMode(int value) {
    if (busy || value == mode) return;
    setState(() {
      mode = value;
      foods = [];
      publicFoods = [];
      indianFoods = [];
      more = false;
      searched = false;
      error = '';
      page = 1;
    });
    if (mode != 2 || query.text.trim().length >= 2) search();
  }

  void handleFailure(Exception e) {
    if (!mounted) return;
    if (e is AccountFailure || (e is NutritionFailure && e.blocked)) {
      Navigator.pop(context, _FoodSelection(null, failure: e));
    } else {
      setState(
        () => error = e is NutritionFailure
            ? e.message
            : 'Could not load foods. Try again.',
      );
    }
  }

  Future<void> search({bool next = false}) async {
    if (busy) return;
    if (!next && mode == 2 && query.text.trim().length < 2) {
      setState(() => error = 'Enter at least two characters.');
      return;
    }
    setState(() {
      busy = true;
      error = '';
      if (!next) {
        foods = [];
        publicFoods = [];
        indianFoods = [];
        more = false;
        page = 1;
        activeQuery = query.text.trim();
      }
      externalStarsLoaded = false;
      searched = true;
    });
    try {
      if (mode == 1 || mode == 2) {
        final stars = await widget.api.favoriteSources();
        if (!mounted) return;
        setState(() {
          externalFavorites = stars;
          externalStarsLoaded = true;
        });
      }
      if (mode == 1) {
        final requestedPage = next ? page + 1 : 1;
        final result = await widget.api.searchIndian(
          activeQuery,
          page: requestedPage,
        );
        if (mounted)
          setState(() {
            indianFoods = [...indianFoods, ...result.foods];
            more = result.hasMore;
            page = requestedPage;
          });
      } else if (mode == 2) {
        final requestedPage = next ? page + 1 : 1;
        final result = await widget.api.searchPublic(
          activeQuery,
          page: requestedPage,
        );
        if (mounted)
          setState(() {
            publicFoods = [...publicFoods, ...result.foods];
            more = result.hasMore;
            page = requestedPage;
          });
      } else {
        final ids = await widget.api.favorites();
        final result = mode == 3
            ? await widget.api.favoriteFoods(activeQuery, offset: foods.length)
            : await widget.api.search(activeQuery, offset: foods.length);
        if (mounted)
          setState(() {
            favoriteIds = ids;
            foods = [...foods, ...result];
            more = result.length == 30;
          });
      }
    } on NutritionFailure catch (e) {
      handleFailure(e);
    } on AccountFailure catch (e) {
      handleFailure(e);
    } catch (_) {
      if (mounted) setState(() => error = 'Could not load foods. Try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> toggleFavorite(PersonalFood food) async {
    if (busy) return;
    final wanted = !favoriteIds.contains(food.id);
    setState(() => busy = true);
    try {
      await widget.api.setFavorite(food.id, wanted);
    } on NutritionFailure catch (e) {
      handleFailure(e);
      return;
    } on AccountFailure catch (e) {
      handleFailure(e);
      return;
    } catch (_) {
      if (mounted)
        setState(
          () => error = 'Could not change favourite. Refresh and check.',
        );
      return;
    } finally {
      if (mounted) setState(() => busy = false);
    }
    if (mounted) await search();
  }

  // Import only when starring a new external food. Never open a portion
  // dialog or write a diary entry from the star button.
  Future<void> toggleExternal(
    String key,
    Future<PersonalFood> Function() importer,
  ) async {
    if (busy || !externalStarsLoaded) return;
    final existing = externalFavorites[key];
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final id = existing ?? (await importer()).id;
      await widget.api.setFavorite(id, existing == null);
      if (!mounted) return;
      setState(() {
        if (existing == null) {
          externalFavorites[key] = id;
        } else {
          externalFavorites.remove(key);
        }
      });
    } on NutritionFailure catch (e) {
      if (mounted) setState(() => externalStarsLoaded = false);
      handleFailure(e);
    } on AccountFailure catch (e) {
      handleFailure(e);
    } catch (_) {
      if (mounted)
        setState(() {
          externalStarsLoaded = false;
          error = 'Could not change favourite. Refresh and check.';
        });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget externalStar(String key, Future<PersonalFood> Function() importer) {
    final selected = externalFavorites.containsKey(key);
    return IconButton(
      tooltip: !externalStarsLoaded
          ? 'Refresh favourites'
          : selected
          ? 'Remove favourite'
          : 'Add favourite',
      icon: Icon(
        !externalStarsLoaded
            ? Icons.star_border
            : selected
            ? Icons.star
            : Icons.star_border,
        color: externalStarsLoaded && selected
            ? Theme.of(context).colorScheme.primary
            : null,
      ),
      onPressed: busy
          ? null
          : !externalStarsLoaded
          ? () => search()
          : () => toggleExternal(key, importer),
    );
  }

  Future<void> importIndian(IndianFoodHit hit) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final result = await widget.api.importIndian(hit.id);
      if (mounted)
        Navigator.pop(
          context,
          _FoodSelection(result, servingGrams: hit.servingGrams),
        );
    } on NutritionFailure catch (e) {
      handleFailure(e);
    } on AccountFailure catch (e) {
      handleFailure(e);
    } catch (_) {
      if (mounted)
        setState(
          () => error = 'Could not import this Indian dish. Retry safely.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> importFood(PublicFoodHit hit) async {
    if (busy) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final result = await widget.api.importPublic(hit.fdcId);
      if (mounted) Navigator.pop(context, _FoodSelection(result));
    } on NutritionFailure catch (e) {
      handleFailure(e);
    } on AccountFailure catch (e) {
      handleFailure(e);
    } catch (_) {
      if (mounted)
        setState(
          () => error =
              'Could not save this food. Select it again to retry safely.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AlertDialog(
      title: const Text('Choose food'),
      content: SizedBox(
        width: 360,
        height: 420,
        child: Column(
          children: [
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Saved foods'),
                  selected: mode == 0,
                  onSelected: busy ? null : (_) => changeMode(0),
                ),
                ChoiceChip(
                  label: const Text('Favourites'),
                  selected: mode == 3,
                  onSelected: busy ? null : (_) => changeMode(3),
                ),
                ChoiceChip(
                  label: const Text('Indian foods'),
                  selected: mode == 1,
                  onSelected: busy ? null : (_) => changeMode(1),
                ),
                ChoiceChip(
                  label: const Text('USDA'),
                  selected: mode == 2,
                  onSelected: busy ? null : (_) => changeMode(2),
                ),
              ],
            ),
            TextField(
              controller: query,
              maxLength: 120,
              enabled: !busy,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => search(),
              decoration: InputDecoration(
                labelText: mode == 2
                    ? 'Search USDA foods'
                    : mode == 1
                    ? 'Search Indian dishes'
                    : 'Search your foods',
                suffixIcon: IconButton(
                  onPressed: busy ? null : () => search(),
                  icon: const Icon(Icons.search),
                ),
              ),
            ),
            if (busy) const LinearProgressIndicator(),
            Expanded(
              child: ListView(
                children: [
                  if (error.isNotEmpty) Notice(error),
                  if (mode == 1) ...[
                    const Notice(
                      'Data: Katori Indian food nutrition dataset, getkatori.com/data (CC BY 4.0). Recipe estimates; preparation and serving weights vary.',
                    ),
                    if (searched &&
                        indianFoods.isEmpty &&
                        !busy &&
                        error.isEmpty)
                      const Text(
                        'No matching Indian dishes. Try another name or USDA.',
                      ),
                    for (final hit in indianFoods)
                      ListTile(
                        title: Text(hit.name),
                        subtitle: Text(
                          '${_number(hit.kcal)} kcal / 100 g · ${hit.serving}',
                        ),
                        trailing: externalStar(
                          'indian:${hit.id}',
                          () => widget.api.importIndian(hit.id),
                        ),
                        onTap: busy ? null : () => importIndian(hit),
                      ),
                  ] else if (mode == 2) ...[
                    const Notice(
                      'Source: USDA FoodData Central. Search terms are sent to USDA; do not enter personal information. Select a result to save its reference label and review the portion.',
                    ),
                    if (searched &&
                        publicFoods.isEmpty &&
                        !busy &&
                        error.isEmpty)
                      const Text(
                        'No supported foods on this page. Try another name or load more.',
                      ),
                    for (final hit in publicFoods)
                      ListTile(
                        title: Text(hit.name),
                        subtitle: Text('USDA · ${hit.dataType}'),
                        trailing: externalStar(
                          'usda:${hit.fdcId}',
                          () => widget.api.importPublic(hit.fdcId),
                        ),
                        onTap: busy ? null : () => importFood(hit),
                      ),
                  ] else ...[
                    if (foods.isEmpty && !busy && error.isEmpty)
                      const Text(
                        'No saved foods. Try the public database or create a custom food.',
                      ),
                    for (final food in foods)
                      ListTile(
                        title: Text(food.name),
                        subtitle: Text(
                          '${_number(food.per100g.kcal)} kcal / 100 g · ${food.source == "USDA_FDC"
                              ? "USDA"
                              : food.source == "KATORI_INDIAN"
                              ? "Katori · estimate"
                              : "Custom"}',
                        ),
                        trailing: IconButton(
                          tooltip: favoriteIds.contains(food.id)
                              ? 'Remove favourite'
                              : 'Add favourite',
                          icon: Icon(
                            favoriteIds.contains(food.id)
                                ? Icons.star
                                : Icons.star_border,
                          ),
                          onPressed: busy ? null : () => toggleFavorite(food),
                        ),
                        onTap: busy
                            ? null
                            : () =>
                                  Navigator.pop(context, _FoodSelection(food)),
                      ),
                  ],
                  if (more)
                    TextButton(
                      onPressed: busy ? null : () => search(next: true),
                      child: const Text('Load more'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );
}

class _FoodForm extends StatefulWidget {
  const _FoodForm();
  @override
  State<_FoodForm> createState() => _FoodFormState();
}

class _FoodFormState extends State<_FoodForm> {
  final keyForm = GlobalKey<FormState>();
  final name = TextEditingController();
  final values = List.generate(4, (_) => TextEditingController());
  String error = '';
  @override
  void dispose() {
    name.dispose();
    for (final c in values) {
      c.dispose();
    }
    super.dispose();
  }

  void save() {
    if (!keyForm.currentState!.validate()) return;
    final n = [
      for (var i = 0; i < 4; i++)
        nutritionNumber(values[i].text, max: i == 0 ? 1000 : 100)!,
    ];
    if (n[1] + n[2] + n[3] > 100.0000001) {
      setState(
        () => error = 'Total protein, carbs and fat must not exceed 100 g.',
      );
      return;
    }
    Navigator.pop(context, <String, Object?>{
      'name': name.text.trim(),
      'kcalPer100g': n[0],
      'proteinPer100g': n[1],
      'carbsPer100g': n[2],
      'fatPer100g': n[3],
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('New personal food'),
    content: SingleChildScrollView(
      child: Form(
        key: keyForm,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Notice(
              'Enter the label values per 100 grams, not per serving. Saved food labels are immutable.',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: name,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Food name'),
              validator: (v) =>
                  v == null || v.trim().isEmpty || v.trim().length > 120
                  ? 'Enter a name'
                  : null,
            ),
            for (var i = 0; i < 4; i++)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: TextFormField(
                  controller: values[i],
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: [
                      'Energy (kcal)',
                      'Protein (g)',
                      'Carbohydrates (g)',
                      'Fat (g)',
                    ][i],
                  ),
                  validator: (v) =>
                      nutritionNumber(v ?? '', max: i == 0 ? 1000 : 100) == null
                      ? 'Enter a valid number (up to 3 decimals)'
                      : null,
                ),
              ),
            if (error.isNotEmpty) Notice(error),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: save, child: const Text('Save food')),
    ],
  );
}

class _Portion {
  const _Portion(this.meal, this.grams);
  final String meal;
  final double grams;
}

class _PortionDialog extends StatefulWidget {
  const _PortionDialog({
    required this.name,
    required this.meal,
    this.initialGrams = 100,
    this.food,
    this.requireExplicitGrams = false,
    this.templateMode = false,
  });
  final String name, meal;
  final double initialGrams;
  final PersonalFood? food;
  final bool requireExplicitGrams, templateMode;
  @override
  State<_PortionDialog> createState() => _PortionDialogState();
}

class _PortionDialogState extends State<_PortionDialog> {
  final keyForm = GlobalKey<FormState>();
  late String meal = widget.meal;
  late final grams = TextEditingController(
    text: widget.requireExplicitGrams
        ? ''
        : widget.initialGrams
              .toStringAsFixed(3)
              .replaceFirst(RegExp(r'\.?0+$'), ''),
  );
  @override
  void dispose() {
    grams.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final value = nutritionNumber(grams.text, max: 5000, positive: true);
    final food = widget.food;
    return AlertDialog(
      title: Text(widget.name),
      content: SingleChildScrollView(
        child: Form(
          key: keyForm,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!widget.templateMode)
                Wrap(
                  spacing: 6,
                  children: [
                    for (final m in mealNames.entries)
                      ChoiceChip(
                        label: Text(m.value),
                        selected: meal == m.key,
                        onSelected: (_) => setState(() => meal = m.key),
                      ),
                  ],
                ),
              const SizedBox(height: 12),
              TextFormField(
                controller: grams,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(labelText: 'Portion (grams)'),
                onChanged: (_) => setState(() {}),
                validator: (v) =>
                    nutritionNumber(v ?? '', max: 5000, positive: true) == null
                    ? 'Enter 0.001–5000 g, max 3 decimals'
                    : null,
              ),
              if (food != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    '${food.source == "USDA_FDC"
                        ? "USDA FoodData Central"
                        : food.source == "KATORI_INDIAN"
                        ? "Katori · getkatori.com/data (CC BY 4.0), recipe estimate"
                        : "Custom label"} · Per 100 g: ${_number(food.per100g.kcal)} kcal, P ${_number(food.per100g.protein)} g, C ${_number(food.per100g.carbs)} g, F ${_number(food.per100g.fat)} g',
                  ),
                ),
              if (value != null && food != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    'Estimated ${_number(value * food.per100g.kcal / 100)} kcal',
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (keyForm.currentState!.validate())
              Navigator.pop(context, _Portion(meal, value!));
          },
          child: Text(widget.templateMode ? 'Use portion' : 'Save entry'),
        ),
      ],
    );
  }
}

class _GoalDialog extends StatefulWidget {
  const _GoalDialog({this.current});
  final int? current;
  @override
  State<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<_GoalDialog> {
  late final _value = TextEditingController(
    text: widget.current?.toString() ?? '',
  );
  String? _error;
  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Optional calorie reference'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Notice(
            'Use a reference you have already chosen with appropriate guidance. Formivaro does not calculate or recommend a calorie target. Leave unset if calorie tracking is not helpful.',
          ),
          TextField(
            controller: _value,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'kcal per day',
              errorText: _error,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      if (widget.current != null)
        TextButton(
          onPressed: () => Navigator.pop(context, 0),
          child: const Text('Clear'),
        ),
      FilledButton(
        onPressed: () {
          final n = int.tryParse(_value.text.trim());
          if (n == null || n < 1 || n > 10000) {
            setState(() => _error = 'Enter a whole number from 1 to 10,000.');
            return;
          }
          Navigator.pop(context, n);
        },
        child: const Text('Save'),
      ),
    ],
  );
}

class _TemplateNameDialog extends StatefulWidget {
  const _TemplateNameDialog();
  @override
  State<_TemplateNameDialog> createState() => _TemplateNameDialogState();
}

class _TemplateNameDialogState extends State<_TemplateNameDialog> {
  String name = '';
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Name your meal'),
    content: TextField(
      maxLength: 80,
      onChanged: (v) => setState(() => name = v.trim()),
      decoration: const InputDecoration(hintText: 'e.g. Home dal chawal'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: name.isEmpty || name.length > 80
            ? null
            : () => Navigator.pop(context, name),
        child: const Text('Save template'),
      ),
    ],
  );
}
