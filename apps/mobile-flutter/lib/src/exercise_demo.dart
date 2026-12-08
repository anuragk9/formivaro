import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// Original schematic illustrations; not a trainer-reviewed form tutorial.
const animatedExercises = {
  'chair-squat',
  'wall-pushup',
  'bridge',
  'dumbbell-curl',
};

class ExerciseDemo extends StatefulWidget {
  const ExerciseDemo({
    super.key,
    required this.id,
    required this.name,
    required this.instructions,
  });
  final String id, name, instructions;
  @override
  State<ExerciseDemo> createState() => _ExerciseDemoState();
}

class _ExerciseDemoState extends State<ExerciseDemo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animation = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  bool _playing = false;
  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _animation.stop();
      _playing = false;
    }
  }

  void _toggle() {
    setState(() {
      _playing = !_playing;
      if (_playing) {
        _animation.repeat();
      } else {
        _animation.stop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    final scheme = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.name),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 240,
              height: 190,
              child: AnimatedBuilder(
                animation: _animation,
                builder: (_, child) => CustomPaint(
                  painter: _MotionPainter(
                    widget.id,
                    (1 - math.cos(_animation.value * 2 * math.pi)) / 2,
                    scheme.primary,
                    scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            if (!reduced)
              OutlinedButton.icon(
                onPressed: _toggle,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                label: Text(
                  _playing ? 'Pause demonstration' : 'Play demonstration',
                ),
              ),
            if (reduced)
              const Text('Reduced motion: static starting position.'),
            Text(widget.instructions),
            const SizedBox(height: 8),
            const Text(
              'Schematic movement only. Not a trainer-reviewed form guide. Move comfortably and stop for pain.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _MotionPainter extends CustomPainter {
  _MotionPainter(this.id, this.t, this.accent, this.ink);
  final String id;
  final double t;
  final Color accent, ink;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 240, size.height / 190);
    final body = Paint()
      ..color = ink
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final limb = Paint()
      ..color = accent
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final support = Paint()
      ..color = ink.withAlpha(100)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    void line(Offset a, Offset b, [Paint? p]) =>
        canvas.drawLine(a, b, p ?? body);
    void head(Offset p) => canvas.drawCircle(p, 12, body);
    line(const Offset(12, 168), const Offset(228, 168), support);
    if (id == 'chair-squat') {
      final hip = Offset(122 - 25 * t, 92 + 34 * t),
          knee = Offset(128 + 12 * t, 130),
          foot = const Offset(130, 165),
          shoulder = hip + Offset(12 * t, -47);
      line(const Offset(48, 131), const Offset(100, 131), support);
      line(const Offset(48, 131), const Offset(48, 168), support);
      line(const Offset(92, 131), const Offset(92, 168), support);
      line(const Offset(48, 131), const Offset(48, 80), support);
      head(shoulder + const Offset(0, -18));
      line(shoulder, hip);
      line(hip, knee, limb);
      line(knee, foot, limb);
      line(shoulder, shoulder + const Offset(38, 17));
    } else if (id == 'wall-pushup') {
      line(const Offset(197, 22), const Offset(197, 168), support);
      final foot = const Offset(70, 166),
          hip = Offset(102 + 12 * t, 107),
          shoulder = Offset(132 + 28 * t, 50),
          elbow = Offset(162 + 5 * t, 58 + 22 * t),
          hand = const Offset(193, 54);
      head(shoulder + const Offset(6, -19));
      line(foot, hip);
      line(hip, shoulder);
      line(shoulder, elbow, limb);
      line(elbow, hand, limb);
    } else if (id == 'bridge') {
      final shoulder = const Offset(56, 151),
          hip = Offset(111, 150 - 36 * t),
          knee = const Offset(166, 111),
          foot = const Offset(187, 165);
      head(const Offset(36, 151));
      line(shoulder, hip, limb);
      line(hip, knee, limb);
      line(knee, foot);
      line(shoulder, const Offset(91, 164));
    } else {
      const shoulder = Offset(111, 49),
          hip = Offset(111, 109),
          elbow = Offset(121, 86);
      final hand =
          elbow +
          Offset(
            30 * math.sin(t * math.pi * .85),
            36 * math.cos(t * math.pi * .85),
          );
      head(const Offset(111, 29));
      line(shoulder, hip);
      line(hip, const Offset(98, 165));
      line(hip, const Offset(124, 165));
      line(shoulder, elbow);
      line(elbow, hand, limb);
      line(hand + const Offset(-9, 0), hand + const Offset(9, 0), limb);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MotionPainter old) =>
      old.t != t || old.id != id || old.accent != accent || old.ink != ink;
}
