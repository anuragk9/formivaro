import 'package:material_ui/material_ui.dart';
import 'design.dart';
import 'wellness_api.dart';
import 'device_activity.dart';

String formatWellness(num n) =>
    n.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

class WellnessPanel extends StatelessWidget {
  const WellnessPanel({
    super.key,
    required this.history,
    required this.date,
    required this.busy,
    required this.error,
    required this.onRefresh,
    required this.onSave,
    required this.activity,
    required this.onActivity,
    required this.activityMessage,
  });
  final WellnessHistory? history;
  final String date, error, activityMessage;
  final bool busy;
  final VoidCallback onRefresh, onActivity;
  final Future<void> Function(WellnessDay) onSave;
  final DeviceActivity? activity;
  Future<void> _edit(BuildContext context, WellnessDay current) async {
    final result = await showDialog<WellnessDay>(
      context: context,
      builder: (_) => _EditWellness(day: current),
    );
    if (result != null && context.mounted) await onSave(result);
  }

  @override
  Widget build(BuildContext context) {
    final current = history?.day(date) ?? WellnessDay(date, null, null, -1);
    final ready =
        history != null && history!.to == date && !busy && error.isEmpty;
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Daily wellness',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              IconButton(
                tooltip: 'Refresh wellness',
                onPressed: busy ? null : onRefresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (busy) const LinearProgressIndicator(),
          if (error.isNotEmpty) Notice(error),
          Text(date, style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: 12),
          Text(
            current.waterMl == null
                ? 'Water: not logged'
                : 'Water: ${current.waterMl} ml',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final amount in [250, 500])
                OutlinedButton(
                  onPressed: ready && (current.waterMl ?? 0) + amount <= 15000
                      ? () => onSave(
                          WellnessDay(
                            date,
                            (current.waterMl ?? 0) + amount,
                            current.weightKg,
                            current.version,
                          ),
                        )
                      : null,
                  child: Text('+$amount ml'),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            current.weightKg == null
                ? 'Body weight: not logged'
                : 'Body weight: ${formatWellness(current.weightKg!)} kg',
          ),
          TextButton(
            onPressed: ready ? () => _edit(context, current) : null,
            child: const Text('Edit water / weight'),
          ),
          const Divider(),
          const Text(
            'Device activity',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          Text('Steps: ${activity?.steps?.toString() ?? "—"}'),
          Text(
            'Active energy: ${activity?.activeKcal == null ? "—" : "${formatWellness(activity!.activeKcal!)} kcal"}',
          ),
          const Text('Read-only, on this phone. Not uploaded to Formivaro.'),
          if (activityMessage.isNotEmpty) Notice(activityMessage),
          OutlinedButton(
            onPressed: !deviceActivityEnabled || busy ? null : onActivity,
            child: Text(
              deviceActivityEnabled
                  ? 'Read today’s device activity'
                  : 'Health add-on not installed',
            ),
          ),
        ],
      ),
    );
  }
}

class _EditWellness extends StatefulWidget {
  const _EditWellness({required this.day});
  final WellnessDay day;
  @override
  State<_EditWellness> createState() => _EditWellnessState();
}

class _EditWellnessState extends State<_EditWellness> {
  late final water = TextEditingController(
    text: widget.day.waterMl?.toString() ?? '',
  );
  late final weight = TextEditingController(
    text: widget.day.weightKg == null
        ? ''
        : formatWellness(widget.day.weightKg!),
  );
  String error = '';
  @override
  void dispose() {
    water.dispose();
    weight.dispose();
    super.dispose();
  }

  void save() {
    final w = water.text.trim(), k = weight.text.trim();
    final ml = int.tryParse(w), kg = double.tryParse(k);
    if ((w.isNotEmpty && (ml == null || ml < 0 || ml > 15000)) ||
        (k.isNotEmpty &&
            (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(k) ||
                kg == null ||
                !kg.isFinite ||
                kg < 20 ||
                kg > 500))) {
      setState(
        () => error =
            'Enter a valid number (water 0–15000 ml, weight 20–500 kg, up to two decimal places).',
      );
      return;
    }
    Navigator.pop(
      context,
      WellnessDay(widget.day.date, ml, kg, widget.day.version),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Edit daily log'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Leave a field empty to clear its logged value. These are recording limits, not recommended targets.',
          ),
          TextField(
            controller: water,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Water total (ml)'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: weight,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: const InputDecoration(labelText: 'Body weight (kg)'),
          ),
          if (error.isNotEmpty) Text(error),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(onPressed: save, child: const Text('Save')),
    ],
  );
}

class WellnessCharts extends StatelessWidget {
  const WellnessCharts({
    super.key,
    required this.history,
    required this.days,
    required this.busy,
    required this.error,
    required this.onRange,
  });
  final WellnessHistory? history;
  final int days;
  final bool busy;
  final String error;
  final ValueChanged<int> onRange;
  @override
  Widget build(BuildContext context) => PageBody(
    children: [
      const SectionTitle(
        'Wellness history',
        subtitle: 'Only recorded days are shown',
      ),
      Wrap(
        spacing: 8,
        children: [
          for (final n in [7, 30])
            ChoiceChip(
              label: Text('$n days'),
              selected: days == n,
              onSelected: busy ? null : (_) => onRange(n),
            ),
        ],
      ),
      if (busy) const LinearProgressIndicator(),
      if (error.isNotEmpty) Notice(error),
      if (history != null) ...[
        _chart(
          context,
          'Water logged (ml)',
          history!.days
              .where((d) => d.waterMl != null)
              .map((d) => (d.date, d.waterMl!.toDouble()))
              .toList(),
        ),
        _chart(
          context,
          'Weight logged (kg)',
          history!.days
              .where((d) => d.weightKg != null)
              .map((d) => (d.date, d.weightKg!))
              .toList(),
        ),
      ],
    ],
  );
  Widget _chart(
    BuildContext context,
    String title,
    List<(String, double)> values,
  ) {
    final max = values.fold<double>(1, (a, b) => a > b.$2 ? a : b.$2);
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          if (values.isEmpty)
            const Text('No recorded values')
          else
            for (final v in values)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Row(
                  children: [
                    SizedBox(
                      width: 48,
                      child: Text(
                        v.$1.substring(5),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    Expanded(child: LinearProgressIndicator(value: v.$2 / max)),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 72,
                      child: Text(
                        formatWellness(v.$2),
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
              ),
          if (values.isNotEmpty)
            const Text('Bars use a zero baseline; missing days are omitted.'),
        ],
      ),
    );
  }
}
