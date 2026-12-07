import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'design.dart';
import 'preview_state.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.state});
  final PreviewState state;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: PageBody(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: lime,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.bolt_rounded, color: ink, size: 30),
              ),
              const SizedBox(width: 12),
              Text(
                'Formivaro',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ],
          ),
          Container(
            padding: const EdgeInsets.all(25),
            decoration: BoxDecoration(
              color: const Color(0xff142c21),
              borderRadius: BorderRadius.circular(32),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'YOUR FITNESS. YOUR JOURNEY.',
                  style: TextStyle(
                    color: lime,
                    fontSize: 11,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 24),
                Center(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: .05, end: 1),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 650),
                    builder: (context, value, _) => SizedBox(
                      width: 152,
                      height: 152,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox.expand(
                            child: CircularProgressIndicator(
                              value: value * .82,
                              strokeWidth: 13,
                              color: lime,
                              backgroundColor: const Color(0xff355143),
                              strokeCap: StrokeCap.round,
                            ),
                          ),
                          const Icon(
                            Icons.directions_run_rounded,
                            size: 65,
                            color: Colors.white,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'A stronger you,\none day at a time.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    height: 1.13,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Move, eat and recover on your own terms.',
                  style: TextStyle(color: Color(0xffd1e3d5), fontSize: 15),
                ),
              ],
            ),
          ),
          const Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'One place for your everyday fitness',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
                ),
                SizedBox(height: 12),
                Text('Nutrition diary  •  Weekly workouts  •  Progress'),
                SizedBox(height: 10),
                Text('No ads. No subscriptions. No gym required.'),
              ],
            ),
          ),
          FilledButton(
            onPressed: state.start,
            child: const Text('Explore the preview'),
          ),
          OutlinedButton(
            onPressed: () => showPending(
              context,
              'Account sign-in',
              'Secure Keycloak sign-in and registration will be connected in the next increment. This build does not ask for passwords or create accounts.',
            ),
            child: const Text('Sign in / Create account'),
          ),
          const Notice(
            'Development preview only. Use sample data; nothing is stored after the app closes. For adults only.',
          ),
        ],
      ),
    ),
  );
}

class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key, required this.state});
  final PreviewState state;
  Widget choices(
    String label,
    List<String> values,
    String selected,
    ValueChanged<String> onChanged,
  ) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in values)
              ChoiceChip(
                label: Text(value),
                selected: selected == value,
                onSelected: (_) => onChanged(value),
              ),
          ],
        ),
      ],
    ),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Your starting point'),
      leading: IconButton(
        tooltip: 'Back',
        onPressed: state.reset,
        icon: const Icon(Icons.arrow_back_rounded),
      ),
    ),
    body: SafeArea(
      child: PageBody(
        children: [
          const SectionTitle(
            'Make it yours',
            subtitle:
                'Choose sample preferences to explore your dashboard. This does not generate a medical or exercise prescription.',
          ),
          Panel(
            child: CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: state.adult,
              onChanged: (value) => state.setAdult(value ?? false),
              title: const Text('I am 18 or older'),
              subtitle: const Text(
                'Preview self-attestation only; not account verification.',
              ),
              controlAffinity: ListTileControlAffinity.leading,
            ),
          ),
          choices(
            'What is your focus?',
            [
              'General fitness',
              'Build strength',
              'Improve endurance',
              'Mobility',
              'Build muscle',
            ],
            state.goal,
            state.setGoal,
          ),
          choices(
            'Experience',
            ['Beginner', 'Intermediate', 'Advanced'],
            state.experience,
            state.setExperience,
          ),
          choices(
            'Where do you exercise?',
            ['Home / no equipment', 'Home / equipment', 'Gym'],
            state.equipment,
            state.setEquipment,
          ),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Preferred workout days',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (var i = 0; i < weekdays.length; i++)
                      FilterChip(
                        label: Text(weekdays[i]),
                        selected: state.days.contains(i),
                        onSelected: (_) => state.toggleDay(i),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${state.days.length} selected days • rest and recovery matter',
                ),
                const SizedBox(height: 20),
                Text(
                  'Session preference: ${state.duration} min',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Slider(
                  value: state.duration.toDouble(),
                  min: 15,
                  max: 90,
                  divisions: 5,
                  label: '${state.duration} min',
                  onChanged: (v) => state.setDuration(v.round()),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: state.adult && state.days.isNotEmpty
                ? state.finish
                : null,
            child: const Text('Open my dashboard'),
          ),
          const Notice(
            'Health limitations, verified eligibility and the reviewed exercise engine will be added before real workout recommendations.',
          ),
        ],
      ),
    ),
  );
}

class FitnessShell extends StatefulWidget {
  const FitnessShell({super.key, required this.state});
  final PreviewState state;
  @override
  State<FitnessShell> createState() => _FitnessShellState();
}

class _FitnessShellState extends State<FitnessShell> {
  int index = 0;
  void select(int value) => setState(() => index = value);
  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          ['Today', 'Nutrition', 'Workout', 'Progress', 'Profile'][index],
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Chip(
              label: const Text('PREVIEW'),
              visualDensity: VisualDensity.compact,
              labelStyle: TextStyle(
                fontSize: 10,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: IndexedStack(
          index: index,
          children: [
            TodayScreen(state: state, select: select),
            NutritionScreen(state: state),
            WorkoutScreen(state: state),
            ProgressScreen(state: state),
            ProfileScreen(state: state),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: select,
        animationDuration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Today',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_outlined),
            selectedIcon: Icon(Icons.restaurant_rounded),
            label: 'Nutrition',
          ),
          NavigationDestination(
            icon: Icon(Icons.fitness_center_outlined),
            selectedIcon: Icon(Icons.fitness_center_rounded),
            label: 'Workout',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights_rounded),
            label: 'Progress',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline_rounded),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}

void scanPending(BuildContext context) => showPending(
  context,
  'Scan your meal',
  'Camera/gallery permissions and the food-recognition API are not connected yet. No images are uploaded. Try manual sample meal logging in the Nutrition tab.',
);

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.state, required this.select});
  final PreviewState state;
  final ValueChanged<int> select;
  @override
  Widget build(BuildContext context) => PageBody(
    children: [
      SectionTitle(
        'Small steps. Stronger days.',
        subtitle: 'Your focus: ${state.goal}',
      ),
      const Notice('Preview session only • No health records connected.'),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This week',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            const SizedBox(height: 15),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (var i = 0; i < weekdays.length; i++)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: state.days.contains(i)
                          ? Theme.of(context).colorScheme.primaryContainer
                          : Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                    ),
                    child: Column(
                      children: [
                        Text(
                          weekdays[i],
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Icon(
                          state.days.contains(i)
                              ? Icons.fitness_center_rounded
                              : Icons.hotel_outlined,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${state.days.length} preferred workout days · ${state.duration} min each',
            ),
          ],
        ),
      ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Nutrition diary',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xffdceccf),
                  ),
                  child: const Icon(
                    Icons.restaurant_rounded,
                    color: ink,
                    size: 30,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${state.calories} kcal',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        state.meals.isEmpty
                            ? 'No sample meals logged'
                            : '${state.meals.length} sample meal(s) logged',
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Notice(
              'No calorie target set. Macro totals are not available yet.',
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => select(1),
              child: const Text('Open nutrition diary'),
            ),
          ],
        ),
      ),
      FilledButton.icon(
        onPressed: () => scanPending(context),
        icon: const Icon(Icons.document_scanner_outlined),
        label: const Text('Scan your meal'),
      ),
      LayoutBuilder(
        builder: (context, constraints) {
          final tiles = [
            const MetricTile(
              icon: Icons.local_fire_department_outlined,
              title: 'Active calories',
              value: '—',
              detail: 'Not connected',
            ),
            const MetricTile(
              icon: Icons.directions_walk_rounded,
              title: 'Steps',
              value: '—',
              detail: 'Not connected',
            ),
            MetricTile(
              icon: Icons.water_drop_outlined,
              title: 'Sample water',
              value: '${state.waterMl} ml',
              detail: 'This session',
            ),
            const MetricTile(
              icon: Icons.monitor_weight_outlined,
              title: 'Weight',
              value: '—',
              detail: 'Not recorded',
            ),
          ];
          final width =
              constraints.maxWidth < 330 ||
                  MediaQuery.textScalerOf(context).scale(16) > 22
              ? constraints.maxWidth
              : (constraints.maxWidth - 12) / 2;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final tile in tiles) SizedBox(width: width, child: tile),
            ],
          );
        },
      ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Hydration',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            const SizedBox(height: 8),
            Text('${state.waterMl} ml in this preview session'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: state.addWater,
                  icon: const Icon(Icons.add),
                  label: const Text('250 ml'),
                ),
                OutlinedButton(
                  onPressed: state.waterMl == 0 ? null : state.removeWater,
                  child: const Text('Undo 250 ml'),
                ),
              ],
            ),
          ],
        ),
      ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Your workout space',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            const SizedBox(height: 8),
            const Text(
              'Your weekly preferences are ready. A reviewed exercise plan will be generated in a future increment.',
            ),
            const SizedBox(height: 14),
            FilledButton.tonal(
              onPressed: () => select(2),
              child: const Text('View workout preferences'),
            ),
          ],
        ),
      ),
    ],
  );
}

class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.detail,
  });
  final IconData icon;
  final String title, value, detail;
  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.all(15),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Theme.of(context).colorScheme.primary, size: 25),
        const SizedBox(height: 10),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        ),
        Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text(detail, style: Theme.of(context).textTheme.bodySmall),
      ],
    ),
  );
}

class NutritionScreen extends StatelessWidget {
  const NutritionScreen({super.key, required this.state});
  final PreviewState state;
  @override
  Widget build(BuildContext context) => PageBody(
    children: [
      const SectionTitle(
        'Fuel your day',
        subtitle: 'Build a sample diary and explore the logging experience.',
      ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Logged energy • preview'),
            const SizedBox(height: 8),
            Text(
              '${state.calories} kcal',
              style: Theme.of(
                context,
              ).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Notice(
              'Values are entered by you, not estimated by the app.',
            ),
          ],
        ),
      ),
      FilledButton.icon(
        onPressed: () => scanPending(context),
        icon: const Icon(Icons.camera_alt_outlined),
        label: const Text('Scan your meal'),
      ),
      OutlinedButton.icon(
        onPressed: () async {
          final meal = await showModalBottomSheet<PreviewMeal>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            builder: (_) => const MealEditor(),
          );
          if (meal != null && context.mounted)
            state.addMeal(meal.name, meal.calories);
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add sample meal'),
      ),
      const SectionTitle('Session diary'),
      if (state.meals.isEmpty)
        const Panel(
          child: Column(
            children: [
              Icon(Icons.restaurant_menu_rounded, size: 40),
              SizedBox(height: 12),
              Text(
                'Your diary is empty',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 6),
              Text(
                'Add a sample meal to see the totals update.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      for (final meal in state.meals)
        Panel(
          padding: const EdgeInsets.all(12),
          child: ListTile(
            leading: const Icon(Icons.restaurant_rounded),
            title: Text(meal.name),
            subtitle: Text('${meal.calories} kcal · manually entered'),
            trailing: IconButton(
              tooltip: 'Remove ${meal.name}',
              onPressed: () => state.removeMeal(meal),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          ),
        ),
    ],
  );
}

class MealEditor extends StatefulWidget {
  const MealEditor({super.key});
  @override
  State<MealEditor> createState() => _MealEditorState();
}

class _MealEditorState extends State<MealEditor> {
  final form = GlobalKey<FormState>();
  final name = TextEditingController();
  final kcal = TextEditingController();
  @override
  void dispose() {
    name.dispose();
    kcal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        24,
        8,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTitle(
              'Add sample meal',
              subtitle:
                  'For UI testing only. No account or database is connected.',
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: name,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Meal name'),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Enter a meal name' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: kcal,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(5),
              ],
              decoration: const InputDecoration(labelText: 'Energy (kcal)'),
              validator: (v) =>
                  int.tryParse(v ?? '') == null ? 'Enter a whole number' : null,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate())
                  Navigator.pop(
                    context,
                    PreviewMeal(name.text.trim(), int.parse(kcal.text)),
                  );
              },
              child: const Text('Save sample meal'),
            ),
          ],
        ),
      ),
    ),
  );
}

class WorkoutScreen extends StatelessWidget {
  const WorkoutScreen({super.key, required this.state});
  final PreviewState state;
  @override
  Widget build(BuildContext context) => PageBody(
    children: [
      SectionTitle(
        'Your weekly rhythm',
        subtitle: '${state.goal} · ${state.experience}',
      ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Training preferences',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Text(state.equipment),
            Text('${state.duration} minutes per preferred session'),
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (var i = 0; i < weekdays.length; i++)
                  FilterChip(
                    label: Text(weekdays[i]),
                    selected: state.days.contains(i),
                    onSelected: (_) {
                      if (!state.days.contains(i) || state.days.length > 1)
                        state.toggleDay(i);
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
      for (var i = 0; i < weekdays.length; i++)
        Panel(
          padding: const EdgeInsets.all(12),
          child: ListTile(
            leading: Icon(
              state.days.contains(i)
                  ? Icons.fitness_center_rounded
                  : Icons.hotel_outlined,
              color: Theme.of(context).colorScheme.primary,
            ),
            title: Text(weekdays[i]),
            subtitle: Text(
              state.days.contains(i)
                  ? 'Preferred training day'
                  : 'Recovery / unscheduled',
            ),
          ),
        ),
      const Notice(
        'This is your preferred schedule, not a validated workout prescription. Exercise names, animations, sets and safety checks will come from the reviewed catalogue.',
      ),
      FilledButton.tonal(
        onPressed: () => showPending(
          context,
          'Workout generation',
          'The exercise catalogue and safety-reviewed planner are not implemented yet. This screen only previews your preferences.',
        ),
        child: const Text('Explore plan generation'),
      ),
    ],
  );
}

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key, required this.state});
  final PreviewState state;
  @override
  Widget build(BuildContext context) => PageBody(
    children: [
      const SectionTitle(
        'Progress at your pace',
        subtitle: 'Consistency matters more than perfection.',
      ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Preview session summary',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            const SizedBox(height: 18),
            MetricTile(
              icon: Icons.restaurant_outlined,
              title: 'Sample meals',
              value: '${state.meals.length}',
              detail: '${state.calories} kcal entered',
            ),
            const SizedBox(height: 12),
            MetricTile(
              icon: Icons.water_drop_outlined,
              title: 'Sample water',
              value: '${state.waterMl} ml',
              detail: 'Current preview only',
            ),
            const SizedBox(height: 12),
            MetricTile(
              icon: Icons.calendar_today_outlined,
              title: 'Preferred workout days',
              value: '${state.days.length} / 7',
              detail: 'Not completed sessions',
            ),
          ],
        ),
      ),
      const Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your trends',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
            SizedBox(height: 14),
            Center(child: Icon(Icons.show_chart_rounded, size: 60)),
            SizedBox(height: 10),
            Text('No historical data yet.'),
            SizedBox(height: 6),
            Text(
              'Week, month and one-year reports will be available once real records and health sync are connected.',
            ),
          ],
        ),
      ),
    ],
  );
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key, required this.state});
  final PreviewState state;
  @override
  Widget build(BuildContext context) => PageBody(
    children: [
      const SectionTitle(
        'Make Formivaro yours',
        subtitle: 'Your preferences, on your terms.',
      ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Appearance',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final option in ThemeMode.values)
                  ChoiceChip(
                    label: Text(switch (option) {
                      ThemeMode.system => 'System',
                      ThemeMode.light => 'Light',
                      ThemeMode.dark => 'Dark',
                    }),
                    selected: state.themeMode == option,
                    onSelected: (_) => state.setTheme(option),
                  ),
              ],
            ),
          ],
        ),
      ),
      Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Privacy & account',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            const Notice(
              'No signed-in account. Preview entries are kept in memory and cleared on reset or process restart.',
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => showPending(
                context,
                'Account and privacy',
                'Keycloak sign-in, health permissions, export and deletion of server records are not connected yet. You can clear all preview entries below.',
              ),
              child: const Text('Account and privacy'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () async {
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Reset preview?'),
                    content: const Text(
                      'This clears your sample meals, hydration and workout preferences.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Reset'),
                      ),
                    ],
                  ),
                );
                if (confirmed == true && context.mounted) state.reset();
              },
              child: const Text('Reset preview'),
            ),
          ],
        ),
      ),
      const BackendStatus(),
      const Notice(
        'No advertisements, subscriptions or gym membership requirements in the initial release.',
      ),
    ],
  );
}

class BackendStatus extends StatefulWidget {
  const BackendStatus({super.key});
  @override
  State<BackendStatus> createState() => _BackendStatusState();
}

class _BackendStatusState extends State<BackendStatus> {
  bool busy = false;
  String status = 'Not checked';
  Future<void> check() async {
    setState(() {
      busy = true;
      status = 'Checking…';
    });
    try {
      const base = String.fromEnvironment(
        'API_BASE_URL',
        defaultValue: 'http://127.0.0.1:8080',
      );
      final response = await http
          .get(Uri.parse('$base/api/v1/status'))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode != 200)
        throw const FormatException('Unexpected status');
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      if (mounted)
        setState(
          () => status = '${data['status']} · Database ${data['database']}',
        );
    } catch (_) {
      if (mounted)
        setState(() => status = 'Unavailable — check the local backend.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Developer connection',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        Text(status),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: busy ? null : check,
          child: const Text('Check connection'),
        ),
        const SizedBox(height: 6),
        const Notice(
          'Checks only the public backend status endpoint. No fitness data is sent.',
        ),
      ],
    ),
  );
}
