import 'package:material_ui/material_ui.dart';

/// Broad target regions, not a clinical anatomy illustration.
const exerciseTargets = <String, (String, String)>{
  'chair-squat': ('Quads, Glutes', 'Core'),
  'wall-pushup': ('Chest, Triceps', 'Front delts'),
  'bridge': ('Glutes', 'Hamstrings, Core'),
  'bird-dog': ('Core, Lower back', 'Glutes'),
  'calf-raise': ('Calves', ''),
  'prone-w': ('Upper back, Rear delts', ''),
  'dumbbell-row': ('Lats, Upper back', 'Biceps, Rear delts'),
  'goblet-squat': ('Quads, Glutes', 'Core'),
  'dumbbell-press': ('Chest, Triceps', 'Front delts'),
  'dumbbell-curl': ('Biceps', 'Forearms'),
  'heel-slide': ('Hamstrings', 'Hip flexors'),
  'shoulder-roll': ('Upper traps', ''),
  'seated-knee-extension': ('Quads', ''),
  'wall-slide': ('Shoulders mobility', 'Upper back'),
  'standing-march': ('Hip flexors', 'Core'),
  'seated-ankle-pump': ('Calves, Shin', ''),
  'barbell-bench-press': ('Chest', 'Front delts, Triceps'),
  'incline-dumbbell-press': ('Chest', 'Front delts, Triceps'),
  'chest-press-machine': ('Chest', 'Front delts, Triceps'),
  'pec-deck': ('Chest', 'Front delts'),
  'lat-pulldown': ('Lats', 'Biceps, Upper back'),
  'seated-cable-row': ('Lats, Upper back', 'Biceps, Rear delts'),
  'dumbbell-shoulder-press': ('Front delts, Side delts', 'Triceps'),
  'lateral-raise': ('Side delts', 'Upper back'),
  'barbell-curl': ('Biceps', 'Forearms'),
  'hammer-curl': ('Biceps, Forearms', ''),
  'triceps-pushdown': ('Triceps', 'Forearms'),
  'leg-press': ('Quads, Glutes', 'Hamstrings'),
  'leg-extension': ('Quads', ''),
  'leg-curl': ('Hamstrings', 'Calves'),
  'barbell-squat': ('Quads, Glutes', 'Core'),
  'romanian-deadlift': ('Hamstrings, Glutes', 'Lower back'),
  'dumbbell-shrug': ('Upper traps', ''),
  'standing-calf-machine': ('Calves', ''),
  'cable-face-pull': ('Rear delts, Upper back', 'Biceps'),
  'ab-crunch': ('Core', ''),
  'flat-dumbbell-bench': ('Chest', 'Front delts, Triceps'),
  'incline-barbell-press': ('Chest, Front delts', 'Triceps'),
  'cable-crossover': ('Chest', 'Front delts'),
  'dumbbell-fly': ('Chest', 'Front delts'),
  'reverse-pec-deck': ('Rear delts, Upper back', ''),
  'straight-arm-pulldown': ('Lats', 'Triceps'),
  'chest-supported-row': ('Lats, Upper back', 'Biceps, Rear delts'),
  'one-arm-cable-row': ('Lats, Upper back', 'Biceps'),
  'front-raise': ('Front delts', 'Upper traps'),
  'machine-shoulder-press': ('Front delts, Side delts', 'Triceps'),
  'cable-lateral-raise': ('Side delts', 'Upper traps'),
  'preacher-curl': ('Biceps', 'Forearms'),
  'incline-curl': ('Biceps', 'Forearms'),
  'cable-curl': ('Biceps', 'Forearms'),
  'rope-pushdown': ('Triceps', 'Forearms'),
  'overhead-rope-extension': ('Triceps', 'Core'),
  'hack-squat': ('Quads, Glutes', 'Hamstrings'),
  'lying-leg-curl': ('Hamstrings', 'Calves'),
  'seated-calf-raise': ('Calves', ''),
  'dumbbell-step-up': ('Quads, Glutes', 'Core'),
  'hip-thrust-machine': ('Glutes', 'Hamstrings, Core'),
  'cable-crunch': ('Core', ''),
  'reverse-crunch': ('Core', 'Hip flexors'),
  'push-up': ('Chest, Triceps', 'Front delts, Core'),
  'decline-dumbbell-press': ("Chest", "Triceps, Front delts"),
  'smith-bench-press': ("Chest", "Triceps, Front delts"),
  'low-cable-fly': ("Chest", "Front delts"),
  'high-cable-fly': ("Chest", "Front delts"),
  'incline-push-up': ("Chest, Triceps", "Front delts, Core"),
  'close-grip-bench': ("Triceps, Chest", "Front delts"),
  'assisted-pull-up': ("Lats", "Biceps, Upper back"),
  'wide-lat-pulldown': ("Lats", "Biceps, Upper back"),
  'close-lat-pulldown': ("Lats", "Biceps, Upper back"),
  'underhand-lat-pulldown': ("Lats", "Biceps, Upper back"),
  'barbell-row': ("Lats, Upper back", "Biceps, Lower back"),
  't-bar-row': ("Lats, Upper back", "Biceps, Rear delts"),
  'back-extension': ("Lower back, Glutes", "Hamstrings"),
  'seated-dumbbell-press': ("Front delts, Side delts", "Triceps"),
  'arnold-press': ("Front delts, Side delts", "Triceps"),
  'bent-over-rear-fly': ("Rear delts", "Upper back"),
  'barbell-shrug': ("Upper traps", "Forearms"),
  'single-arm-side-raise': ("Side delts", "Upper traps"),
  'concentration-curl': ("Biceps", "Forearms"),
  'ez-bar-curl': ("Biceps", "Forearms"),
  'reverse-barbell-curl': ("Forearms", "Biceps"),
  'rope-hammer-curl': ("Biceps, Forearms", ""),
  'seated-dumbbell-curl': ("Biceps", "Forearms"),
  'single-arm-pushdown': ("Triceps", "Forearms"),
  'dumbbell-overhead-extension': ("Triceps", "Core"),
  'dumbbell-kickback': ("Triceps", "Rear delts"),
  'smith-squat': ("Quads, Glutes", "Core"),
  'front-barbell-squat': ("Quads, Glutes", "Core"),
  'dumbbell-reverse-lunge': ("Quads, Glutes", "Hamstrings, Core"),
  'bodyweight-squat': ("Quads, Glutes", "Core"),
  'static-split-squat': ("Quads, Glutes", "Core"),
  'single-leg-press': ("Quads, Glutes", "Hamstrings"),
  'standing-leg-curl': ("Hamstrings", "Calves"),
  'barbell-hip-thrust': ("Glutes", "Hamstrings, Core"),
  'dumbbell-rdl': ("Hamstrings, Glutes", "Lower back"),
  'seated-dumbbell-calf': ("Calves", ""),
  'single-leg-calf': ("Calves", ""),
  'quadruped-rock-back': ("Core", "Glutes"),
  'dead-bug': ("Core", "Hip flexors"),
  'side-lying-leg-raise': ("Glutes", "Core"),
  'seated-knee-tuck': ("Core", "Hip flexors"),
  'standing-cable-rotation': ("Core", "Shoulders mobility"),
};

class ExerciseMuscles extends StatelessWidget {
  const ExerciseMuscles({super.key, required this.id});
  final String id;
  @override
  Widget build(BuildContext context) {
    final target = exerciseTargets[id];
    if (target == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Target muscles', style: Theme.of(context).textTheme.titleMedium),
        SizedBox(
          height: 230,
          width: double.infinity,
          child: CustomPaint(
            painter: _MusclePainter(
              target.$1,
              target.$2,
              scheme.onSurface,
              scheme.surfaceContainerHighest,
            ),
          ),
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [Text('Front'), Text('Back')],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            const Icon(Icons.circle, size: 14, color: Color(0xffe53935)),
            const SizedBox(width: 8),
            Expanded(child: Text('Primary: ${target.$1}')),
          ],
        ),
        if (target.$2.isNotEmpty)
          Row(
            children: [
              const Icon(Icons.circle, size: 14, color: Color(0xfff2a65a)),
              const SizedBox(width: 8),
              Expanded(child: Text('Supporting: ${target.$2}')),
            ],
          ),
      ],
    );
  }
}

class _MusclePainter extends CustomPainter {
  _MusclePainter(this.primary, this.secondary, this.ink, this.base);
  final String primary, secondary;
  final Color ink, base;
  @override
  void paint(Canvas canvas, Size size) {
    final scale = (size.width / 240).clamp(0.0, size.height / 230).toDouble();
    canvas.save();
    canvas.translate(
      (size.width - 240 * scale) / 2,
      (size.height - 230 * scale) / 2,
    );
    canvas.scale(scale);
    for (final back in [false, true]) {
      canvas.save();
      canvas.translate(back ? 180 : 60, 0);
      final outline = Paint()
        ..color = ink.withAlpha(120)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8;
      Color color(String name) {
        bool has(String s) =>
            s.split(', ').contains(name) ||
            (name == 'Front delts' ||
                    name == 'Side delts' ||
                    name == 'Rear delts') &&
                s.contains('Shoulders mobility');
        return has(primary)
            ? const Color(0xffe53935)
            : has(secondary)
            ? const Color(0xfff2a65a)
            : base;
      }

      void shape(List<Offset> points, String muscle) {
        final p = Path()..moveTo(points.first.dx, points.first.dy);
        for (final q in points.skip(1)) {
          p.lineTo(q.dx, q.dy);
        }
        p.close();
        canvas.drawPath(p, Paint()..color = color(muscle));
        canvas.drawPath(p, outline);
      }

      void oval(double x, double y, double w, double h, String muscle) {
        final r = Rect.fromCenter(center: Offset(x, y), width: w, height: h);
        canvas.drawOval(r, Paint()..color = color(muscle));
        canvas.drawOval(r, outline);
      }

      oval(0, 17, 23, 29, '');
      oval(0, 35, 14, 15, '');
      for (final side in [-1.0, 1.0]) {
        canvas.save();
        canvas.scale(side, 1);
        // Torso, pelvis and neutral silhouette.
        shape(const [
          Offset(0, 40),
          Offset(16, 38),
          Offset(27, 48),
          Offset(22, 77),
          Offset(15, 98),
          Offset(20, 117),
          Offset(0, 123),
        ], '');
        shape(const [
          Offset(17, 39),
          Offset(30, 42),
          Offset(36, 53),
          Offset(31, 66),
          Offset(22, 61),
          Offset(20, 48),
        ], back ? 'Rear delts' : 'Front delts');
        oval(30, 53, 12, 17, 'Side delts');
        shape(const [
          Offset(25, 63),
          Offset(34, 62),
          Offset(39, 91),
          Offset(31, 101),
          Offset(24, 87),
        ], back ? 'Triceps' : 'Biceps');
        shape(const [
          Offset(31, 98),
          Offset(39, 94),
          Offset(47, 119),
          Offset(43, 134),
          Offset(37, 125),
        ], 'Forearms');
        oval(45, 136, 9, 15, '');
        if (back) {
          shape(const [
            Offset(0, 40),
            Offset(16, 38),
            Offset(23, 46),
            Offset(10, 61),
            Offset(0, 69),
          ], 'Upper traps');
          shape(const [
            Offset(0, 70),
            Offset(11, 55),
            Offset(22, 62),
            Offset(18, 75),
            Offset(5, 88),
            Offset(0, 84),
          ], 'Upper back');
          shape(const [
            Offset(22, 70),
            Offset(18, 95),
            Offset(8, 106),
            Offset(4, 83),
            Offset(15, 79),
          ], 'Lats');
          shape(const [
            Offset(1, 85),
            Offset(7, 94),
            Offset(9, 112),
            Offset(0, 115),
          ], 'Lower back');
          oval(11, 117, 23, 25, 'Glutes');
        } else {
          shape(const [
            Offset(1, 44),
            Offset(18, 42),
            Offset(24, 54),
            Offset(17, 66),
            Offset(1, 68),
          ], 'Chest');
          for (var i = 0; i < 3; i++) {
            oval(5, 76 + i * 9, 9, 8, 'Core');
          }
          shape(const [
            Offset(14, 71),
            Offset(20, 70),
            Offset(16, 99),
            Offset(9, 103),
          ], 'Core');
          shape(const [
            Offset(1, 106),
            Offset(15, 102),
            Offset(20, 117),
            Offset(6, 123),
          ], 'Hip flexors');
        }
        shape(const [
          Offset(4, 122),
          Offset(21, 120),
          Offset(22, 139),
          Offset(16, 167),
          Offset(6, 168),
          Offset(1, 141),
        ], back ? 'Hamstrings' : 'Quads');
        oval(12, 170, 13, 12, '');
        shape(const [
          Offset(6, 176),
          Offset(17, 175),
          Offset(20, 188),
          Offset(14, 211),
          Offset(7, 211),
          Offset(3, 189),
        ], back ? 'Calves' : 'Shin');
        if (!back)
          shape(const [
            Offset(15, 178),
            Offset(19, 186),
            Offset(15, 203),
            Offset(11, 202),
          ], 'Calves');
        oval(12, 218, 16, 12, '');
        canvas.restore();
      }
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MusclePainter old) =>
      old.primary != primary ||
      old.secondary != secondary ||
      old.ink != ink ||
      old.base != base;
}
