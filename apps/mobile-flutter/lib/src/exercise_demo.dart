import 'dart:math' as math;
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'exercise_muscles.dart';
import 'gym_motion.dart';

/// Original schematic illustrations; not a trainer-reviewed form tutorial.
const gymAnimatedExercises = {
  'barbell-bench-press',
  'incline-dumbbell-press',
  'chest-press-machine',
  'pec-deck',
  'lat-pulldown',
  'seated-cable-row',
  'dumbbell-shoulder-press',
  'lateral-raise',
  'barbell-curl',
  'hammer-curl',
  'triceps-pushdown',
  'leg-press',
  'leg-extension',
  'leg-curl',
  'barbell-squat',
  'romanian-deadlift',
  'dumbbell-shrug',
  'standing-calf-machine',
  'cable-face-pull',
  'ab-crunch',
};
const animatedExercises = {
  ...gymAnimatedExercises,
  'chair-squat',
  'wall-pushup',
  'bridge',
  'bird-dog',
  'calf-raise',
  'prone-w',
  'dumbbell-row',
  'goblet-squat',
  'dumbbell-press',
  'dumbbell-curl',
  'heel-slide',
  'shoulder-roll',
  'seated-knee-extension',
  'wall-slide',
  'standing-march',
  'seated-ankle-pump',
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
  String? _mediaAsset, _mediaCredit, _posterAsset, _peakAsset;
  bool _showPeak = false;
  @override
  void initState() {
    super.initState();
    _loadMedia();
  }

  Future<void> _loadMedia() async {
    try {
      final raw = await rootBundle.loadString(
        'assets/exercise_media/manifest.json',
      );
      final row = (jsonDecode(raw) as Map<String, dynamic>)[widget.id];
      if (row is! Map<String, dynamic>) return;
      final asset = row['asset'],
          poster = row['poster'],
          peak = row['peak'],
          credit = row['credit'];
      if (credit is! String || credit.trim().isEmpty) return;
      final expected = 'assets/exercise_media/${widget.id}';
      final validGif = asset is String && asset == '$expected.gif';
      final validPoster =
          poster is String &&
          ['$expected.webp', '$expected.jpg', '$expected.png'].contains(poster);
      if (!validGif && !validPoster) return;
      if (mounted)
        setState(() {
          _mediaAsset = validGif ? asset : null;
          _posterAsset = validPoster ? poster : null;
          _peakAsset =
              validPoster && peak is String && peak == '$expected-peak.webp'
              ? peak
              : null;
          _mediaCredit = credit;
        });
    } catch (_) {
      /* Optional reviewed media; retain honest fallback. */
    }
  }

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
            if (_mediaAsset != null && _playing && !reduced)
              SizedBox(
                width: 280,
                height: 200,
                child: Image.asset(
                  _mediaAsset!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, error, stack) => const Center(
                    child: Text(
                      'Media unavailable. Pause to view the movement sketch.',
                    ),
                  ),
                ),
              )
            else if (_posterAsset != null &&
                (!_playing ||
                    reduced ||
                    !animatedExercises.contains(widget.id)))
              SizedBox(
                width: 300,
                height: 260,
                child: Image.asset(
                  _showPeak && _peakAsset != null ? _peakAsset! : _posterAsset!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, error, stack) => const Center(
                    child: Text(
                      'Illustration unavailable. See muscle map and instructions.',
                    ),
                  ),
                ),
              )
            else if (animatedExercises.contains(widget.id))
              SizedBox(
                width: 280,
                height: 200,
                child: AnimatedBuilder(
                  animation: _animation,
                  builder: (_, child) {
                    final phase = reduced
                        ? 0.0
                        : (1 - math.cos(_animation.value * 2 * math.pi)) / 2;
                    return CustomPaint(
                      painter: gymAnimatedExercises.contains(widget.id)
                          ? GymMotionPainter(
                              widget.id,
                              phase,
                              scheme.onSurfaceVariant,
                            )
                          : _MotionPainter(
                              widget.id,
                              phase,
                              scheme.primary,
                              scheme.onSurfaceVariant,
                            ),
                    );
                  },
                ),
              )
            else
              const Text(
                'Movement media not installed. See target muscles and written instructions below.',
              ),
            if (_posterAsset != null && !_playing && _peakAsset != null)
              OutlinedButton(
                onPressed: () => setState(() => _showPeak = !_showPeak),
                child: Text(_showPeak ? 'Show start pose' : 'Show end pose'),
              ),
            if (_posterAsset != null && !_playing)
              const Text('Reviewed still illustration (not motion).'),
            if (!reduced &&
                (animatedExercises.contains(widget.id) || _mediaAsset != null))
              OutlinedButton.icon(
                onPressed: _toggle,
                icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
                label: Text(
                  _playing ? 'Pause demonstration' : 'Play demonstration',
                ),
              ),
            if (reduced && animatedExercises.contains(widget.id))
              const Text('Reduced motion: static starting position.'),
            if (_mediaCredit != null)
              Text(_mediaCredit!, style: Theme.of(context).textTheme.bodySmall),
            if (_mediaAsset != null && !_playing && !reduced)
              const Text('Play to view the bundled animation.'),
            const Divider(),
            ExerciseMuscles(id: widget.id),
            const Divider(),
            Text(widget.instructions),
            const SizedBox(height: 8),
            const Text(
              'Red on the muscle map shows primary targets; orange shows supporting muscles. Motion sketches illustrate movement, not exact muscle activation or a trainer-reviewed form guide. Move comfortably and stop for pain.',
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
    } else if (id == 'dumbbell-curl') {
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
    } else if (id == 'bird-dog') {
      // Side view: one arm and the opposite leg extend from quadruped.
      const shoulder = Offset(149, 97),
          hip = Offset(87, 97),
          supportHand = Offset(155, 166),
          supportKnee = Offset(87, 165);
      final hand = Offset(149 + 67 * t, 166 - 69 * t),
          knee = Offset(87 - 31 * t, 165 - 68 * t),
          foot = Offset(50 - 30 * t, 165 - 68 * t);
      head(const Offset(171, 84));
      line(shoulder, hip);
      line(shoulder, supportHand);
      line(hip, supportKnee);
      line(supportKnee, const Offset(53, 165));
      line(shoulder, hand, limb);
      line(hip, knee, limb);
      line(knee, foot, limb);
    } else if (id == 'calf-raise') {
      line(const Offset(195, 22), const Offset(195, 168), support);
      final shoulder = Offset(120, 48 - 9 * t),
          hip = Offset(120, 106 - 9 * t),
          ankle = Offset(121, 160 - 9 * t);
      head(shoulder + const Offset(0, -18));
      line(shoulder, hip);
      line(hip, ankle);
      line(shoulder, const Offset(191, 66));
      line(ankle, const Offset(140, 166), limb);
      line(ankle + const Offset(-7, 2), ankle, limb);
    } else if (id == 'prone-w') {
      // Oblique overhead schematic; short lift is shown with shadow offset.
      const shoulder = Offset(120, 76), hip = Offset(120, 124);
      head(const Offset(120, 54));
      line(shoulder, hip);
      line(hip, const Offset(105, 161));
      line(hip, const Offset(135, 161));
      for (final side in [-1.0, 1.0]) {
        final elbow = Offset(120 + side * 38, 98 - 8 * t),
            hand = Offset(120 + side * 57, 72 - 8 * t);
        line(Offset(120 + side * 9, 77), elbow, limb);
        line(elbow, hand, limb);
        line(
          elbow + Offset(0, 4 + 6 * t),
          hand + Offset(0, 4 + 6 * t),
          support,
        );
      }
    } else if (id == 'dumbbell-row') {
      line(const Offset(151, 111), const Offset(218, 111), support);
      line(const Offset(160, 111), const Offset(160, 168), support);
      line(const Offset(211, 111), const Offset(211, 168), support);
      const hip = Offset(83, 100), shoulder = Offset(143, 63);
      final elbow = Offset(141 - 44 * t, 106 - 42 * t),
          hand = Offset(141 - 44 * t, 145 - 42 * t);
      head(const Offset(162, 47));
      line(hip, shoulder);
      line(hip, const Offset(77, 136));
      line(const Offset(77, 136), const Offset(72, 165));
      line(hip, const Offset(108, 133));
      line(const Offset(108, 133), const Offset(112, 165));
      line(shoulder, const Offset(180, 111));
      line(shoulder, elbow, limb);
      line(elbow, hand, limb);
      line(hand + const Offset(-10, 0), hand + const Offset(10, 0), limb);
    } else if (id == 'goblet-squat') {
      final hip = Offset(115 - 25 * t, 96 + 30 * t),
          knee = Offset(118 + 26 * t, 132),
          shoulder = hip + Offset(10 * t, -48);
      final hand = shoulder + const Offset(22, 22);
      head(shoulder + const Offset(0, -19));
      line(shoulder, hip);
      line(hip, knee, limb);
      line(knee, const Offset(120, 164), limb);
      line(const Offset(120, 164), const Offset(140, 165));
      line(shoulder, shoulder + const Offset(7, 30));
      line(shoulder + const Offset(7, 30), hand);
      line(hand + const Offset(0, -10), hand + const Offset(0, 10), limb);
    } else if (id == 'dumbbell-press') {
      const shoulder = Offset(72, 151),
          hip = Offset(132, 151),
          knee = Offset(169, 111);
      head(const Offset(51, 151));
      line(shoulder, hip);
      line(hip, knee);
      line(knee, const Offset(194, 165));
      final elbow = Offset(103 - 24 * t, 150 - 41 * t),
          hand = elbow + const Offset(0, -31);
      line(shoulder, elbow, limb);
      line(elbow, hand, limb);
      line(hand + const Offset(-10, 0), hand + const Offset(10, 0), limb);
    } else if (id == 'heel-slide') {
      const shoulder = Offset(61, 150), hip = Offset(116, 153);
      final heel = Offset(216 - 47 * t, 165),
          knee = Offset(166 - 12 * t, 158 - 47 * t);
      head(const Offset(40, 150));
      line(shoulder, hip);
      line(shoulder, const Offset(94, 164));
      line(hip, const Offset(213, 166), support);
      line(hip, knee, limb);
      line(knee, heel, limb);
      line(heel, heel + const Offset(7, -8), limb);
    } else if (id == 'shoulder-roll') {
      // Front view of small shoulder circles; head and trunk remain still.
      const center = Offset(120, 80), hip = Offset(120, 119);
      final phase = t * 2 * math.pi;
      head(const Offset(120, 37));
      line(const Offset(120, 51), hip);
      line(hip, const Offset(104, 165));
      line(hip, const Offset(136, 165));
      for (final side in [-1.0, 1.0]) {
        final shoulder =
            center +
            Offset(side * (29 + 4 * math.cos(phase)), 4 * math.sin(phase));
        final elbow = shoulder + Offset(side * 4, 30);
        line(center, shoulder, limb);
        line(shoulder, elbow);
        line(elbow, elbow + const Offset(0, 25));
      }
    } else if (id == 'seated-knee-extension' || id == 'seated-ankle-pump') {
      line(const Offset(54, 111), const Offset(133, 111), support);
      line(const Offset(54, 64), const Offset(54, 168), support);
      line(const Offset(128, 111), const Offset(128, 168), support);
      const hip = Offset(91, 105),
          shoulder = Offset(91, 51),
          knee = Offset(135, 108);
      head(const Offset(91, 30));
      line(shoulder, hip);
      line(shoulder, const Offset(117, 100));
      line(hip, knee);
      line(knee, const Offset(135, 163), support);
      if (id == 'seated-knee-extension') {
        final angle = t * math.pi / 2 * .88,
            ankle = knee + Offset(55 * math.sin(angle), 55 * math.cos(angle));
        line(knee, ankle, limb);
        line(
          ankle,
          ankle + Offset(17 * math.cos(angle), -17 * math.sin(angle)),
          limb,
        );
      } else {
        final ankle = Offset(135, 162 - 8 * t),
            toe = Offset(157 - 3 * t, 163 - 13 * (1 - t));
        line(knee, ankle);
        line(ankle, toe, limb);
      }
    } else if (id == 'wall-slide') {
      // Front view; both forearms slide along the wall.
      canvas.drawRect(const Rect.fromLTWH(35, 6, 170, 161), support);
      const hip = Offset(120, 112), neck = Offset(120, 55);
      head(const Offset(120, 33));
      line(neck, hip);
      line(hip, const Offset(104, 165));
      line(hip, const Offset(136, 165));
      for (final side in [-1.0, 1.0]) {
        final shoulder = Offset(120 + side * 15, 61),
            elbow = Offset(120 + side * (46 - 8 * t), 83 - 39 * t),
            hand = elbow + const Offset(0, -30);
        line(neck, shoulder);
        line(shoulder, elbow, limb);
        line(elbow, hand, limb);
      }
    } else if (id == 'standing-march') {
      line(const Offset(173, 97), const Offset(213, 97), support);
      line(const Offset(176, 97), const Offset(176, 168), support);
      line(const Offset(209, 97), const Offset(209, 168), support);
      line(const Offset(209, 97), const Offset(209, 53), support);
      const shoulder = Offset(107, 48), hip = Offset(107, 105);
      final knee = Offset(113 + 36 * t, 135 - 29 * t),
          foot = Offset(115 + 21 * t, 164 - 26 * t);
      head(const Offset(107, 29));
      line(shoulder, hip);
      line(shoulder, const Offset(176, 97));
      line(hip, const Offset(101, 165));
      line(hip, knee, limb);
      line(knee, foot, limb);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _MotionPainter old) =>
      old.t != t || old.id != id || old.accent != accent || old.ink != ink;
}
