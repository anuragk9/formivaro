import 'package:material_ui/material_ui.dart';
import 'nutrition_api.dart';
import 'design.dart';

/// Build the entire batch once. The caller retains these IDs on uncertain writes.
List<Map<String, Object?>> templateLogRows(
  List<MealTemplateItem> items,
  List<double> grams,
  String date,
  String meal, {
  String Function()? makeId,
}) {
  if (items.isEmpty ||
      items.length > 20 ||
      items.length != grams.length ||
      !mealNames.containsKey(meal) ||
      grams.any(
        (g) =>
            !g.isFinite ||
            g <= 0 ||
            g > 5000 ||
            (g * 1000 - (g * 1000).round()).abs() > 0.000001,
      )) {
    throw ArgumentError('Invalid meal or portion');
  }
  final id = makeId ?? newNutritionId;
  return [
    for (var i = 0; i < items.length; i++)
      <String, Object?>{
        'id': id(),
        'entry': {
          'foodId': items[i].foodId,
          'date': date,
          'meal': meal,
          'grams': grams[i],
          'expectedVersion': null,
        },
      },
  ];
}

class TemplateReview {
  const TemplateReview(this.name, this.meal, this.grams);
  final String name, meal;
  final List<double> grams;
}

class TemplateReviewDialog extends StatefulWidget {
  const TemplateReviewDialog({
    super.key,
    required this.items,
    required this.date,
    required this.initialMeal,
    required this.initialName,
    this.saveTemplate = false,
  });
  final List<MealTemplateItem> items;
  final String date, initialMeal, initialName;
  final bool saveTemplate;
  @override
  State<TemplateReviewDialog> createState() => _TemplateReviewDialogState();
}

class _TemplateReviewDialogState extends State<TemplateReviewDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.initialName);
  late final _grams = [
    for (final item in widget.items)
      TextEditingController(
        text: item.grams.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), ''),
      ),
  ];
  late String _meal = widget.initialMeal;
  @override
  void dispose() {
    _name.dispose();
    for (final c in _grams) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(
      context,
      TemplateReview(_name.text.trim(), _meal, [
        for (final c in _grams)
          nutritionNumber(c.text, max: 5000, positive: true)!,
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.saveTemplate ? 'Save meal template' : 'Log ${widget.initialName}',
    ),
    content: SizedBox(
      width: 360,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.saveTemplate)
                TextFormField(
                  controller: _name,
                  maxLength: 80,
                  decoration: const InputDecoration(labelText: 'Meal name'),
                  validator: (v) =>
                      v == null || v.trim().isEmpty || v.trim().length > 80
                      ? 'Enter a name (1–80 characters)'
                      : null,
                )
              else ...[
                Text('Diary date: ${widget.date}'),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final m in mealNames.entries)
                      ChoiceChip(
                        label: Text(m.value),
                        selected: _meal == m.key,
                        onSelected: (_) => setState(() => _meal = m.key),
                      ),
                  ],
                ),
              ],
              for (var i = 0; i < widget.items.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.items[i].foodName),
                      TextFormField(
                        key: ValueKey('template-grams-$i'),
                        controller: _grams[i],
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Portion (grams)',
                        ),
                        validator: (v) =>
                            nutritionNumber(
                                  v ?? '',
                                  max: 5000,
                                  positive: true,
                                ) ==
                                null
                            ? 'Enter 0.001–5000 g, max 3 decimals'
                            : null,
                      ),
                    ],
                  ),
                ),
              Notice(
                widget.saveTemplate
                    ? 'Saves a new template only. No diary entries will be added.'
                    : 'Portion changes apply only to this meal. The saved template stays unchanged.',
              ),
            ],
          ),
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _submit,
        child: Text(widget.saveTemplate ? 'Save template' : 'Log meal'),
      ),
    ],
  );
}
