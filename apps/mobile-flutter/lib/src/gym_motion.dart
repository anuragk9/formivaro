import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';

/// Original, simplified motion sketches. Machine designs vary by gym.
class GymMotionPainter extends CustomPainter {
  GymMotionPainter(this.id, this.t, this.ink);
  final String id;
  final double t;
  final Color ink;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    final scale = math.min(size.width / 280, size.height / 200);
    canvas.translate(
      (size.width - 280 * scale) / 2,
      (size.height - 200 * scale) / 2,
    );
    canvas.scale(scale);
    const red = Color(0xffe53935);
    final grey = ink.withAlpha(180), steel = ink.withAlpha(100);
    void line(Offset a, Offset b, {Color? color, double width = 4}) =>
        canvas.drawLine(
          a,
          b,
          Paint()
            ..color = (color ?? steel)
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round,
        );
    void limb(Offset a, Offset b, {bool active = false, double width = 15}) {
      line(a, b, color: grey, width: width);
      if (active)
        line(
          Offset.lerp(a, b, .18)!,
          Offset.lerp(a, b, .8)!,
          color: red,
          width: width * .72,
        );
    }

    void torso(Offset a, Offset b, {bool active = false}) =>
        limb(a, b, active: active, width: 33);
    void head(Offset a) => canvas.drawOval(
      Rect.fromCenter(center: a, width: 22, height: 29),
      Paint()..color = grey,
    );
    void weight(Offset p) {
      line(p + const Offset(-11, 0), p + const Offset(11, 0), width: 5);
      for (final x in [-10.0, 10.0])
        line(p + Offset(x, -8), p + Offset(x, 8), width: 6);
    }

    void bench(Offset a, Offset b) {
      line(a, b, width: 9);
      line(a, a + const Offset(0, 30));
      line(b, b + const Offset(0, 30));
    }

    void machine() {
      line(const Offset(238, 14), const Offset(238, 180), width: 6);
      line(const Offset(200, 180), const Offset(260, 180));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(231, 107 - 15 * t, 15, 53),
          const Radius.circular(3),
        ),
        Paint()..color = steel,
      );
    }

    line(const Offset(12, 181), const Offset(268, 181));
    if (id == 'barbell-bench-press' || id == 'incline-dumbbell-press') {
      final incline = id == 'incline-dumbbell-press';
      final s = Offset(94, incline ? 94 : 139), h = const Offset(155, 142);
      bench(s, h);
      head(s + const Offset(-23, -9));
      torso(s, h, active: true);
      limb(h, const Offset(187, 132));
      limb(const Offset(187, 132), const Offset(202, 179));
      final e = s + Offset(22 * (1 - t), -22 - 25 * t),
          w = e + Offset(-12 * (1 - t), -32);
      limb(s, e);
      limb(e, w);
      weight(w);
      if (!incline) {
        line(const Offset(63, 63), const Offset(63, 178));
        line(const Offset(120, 63), const Offset(120, 178));
      }
    } else if (id == 'chest-press-machine' ||
        id == 'seated-cable-row' ||
        id == 'cable-face-pull') {
      machine();
      final s = Offset(105, id == 'cable-face-pull' ? 55 : 75),
          h = const Offset(105, 130);
      bench(const Offset(83, 141), const Offset(132, 141));
      line(const Offset(80, 61), const Offset(80, 140), width: 8);
      head(s + const Offset(0, -23));
      torso(s, h, active: true);
      limb(h, const Offset(150, 135));
      limb(const Offset(150, 135), const Offset(158, 179));
      final pull = id != 'chest-press-machine', v = pull ? 1 - t : t;
      final e = s + Offset(30 + 16 * v, 22 * (1 - v)),
          w = s + Offset(29 + 60 * v, id == 'cable-face-pull' ? -10 : 10);
      limb(s, e);
      limb(e, w);
      line(w, Offset(238, id == 'cable-face-pull' ? 48 : 80));
      if (pull) line(w + const Offset(0, -7), w + const Offset(0, 7), width: 7);
    } else if (id == 'lat-pulldown' ||
        id == 'dumbbell-shoulder-press' ||
        id == 'lateral-raise' ||
        id == 'pec-deck') {
      final seated = id != 'lateral-raise',
          pull = id == 'lat-pulldown',
          pec = id == 'pec-deck',
          lat = id == 'lateral-raise';
      const s = Offset(140, 65), h = Offset(140, 126);
      if (seated) {
        bench(const Offset(116, 141), const Offset(164, 141));
      }
      if (pull || pec) {
        line(const Offset(48, 15), const Offset(48, 180), width: 5);
        line(const Offset(232, 15), const Offset(232, 180), width: 5);
        line(const Offset(48, 15), const Offset(232, 15), width: 5);
      }
      head(const Offset(140, 36));
      torso(s, h, active: pull || pec);
      for (final sign in [-1.0, 1.0]) {
        final sh = s + Offset(20 * sign, 0);
        limb(h + Offset(10 * sign, 0), Offset(140 + sign * 22, 157));
        limb(Offset(140 + sign * 22, 157), Offset(140 + sign * 27, 179));
        Offset e, w;
        if (lat) {
          final a = t * math.pi / 2;
          e = sh + Offset(sign * 32 * math.sin(a), 32 * math.cos(a));
          w = e + Offset(sign * 28 * math.sin(a), 28 * math.cos(a));
        } else if (pec) {
          e = sh + Offset(sign * (46 - 30 * t), 17);
          w = e + Offset(sign * (19 - 33 * t), -19);
        } else {
          final v = pull ? 1 - t : t;
          e = sh + Offset(sign * (32 - 14 * v), 14 - 43 * v);
          w = e + Offset(sign * 5, -31);
        }
        limb(sh, e, active: lat || (!pull && !pec));
        limb(e, w);
        if (!pull && !pec) weight(w);
        if (pull) line(w, Offset(140, 15));
        if (pec) line(e, Offset(140 + sign * 90, 77));
      }
    } else if ([
      'barbell-curl',
      'hammer-curl',
      'triceps-pushdown',
      'dumbbell-shrug',
    ].contains(id)) {
      final push = id == 'triceps-pushdown', shrug = id == 'dumbbell-shrug';
      if (push) machine();
      final s = Offset(140, 59 - (shrug ? 9 * t : 0)),
          h = const Offset(140, 119);
      head(const Offset(140, 32));
      torso(s, h, active: shrug);
      for (final sign in [-1.0, 1.0]) {
        final sh = s + Offset(sign * 20, 0), e = sh + const Offset(0, 33);
        final a = shrug ? 0.0 : (push ? 1 - t : t) * 2.5;
        final w = e + Offset(sign * 15 * math.sin(a), 32 * math.cos(a));
        limb(sh, e, active: !shrug);
        limb(e, w);
        weight(w);
        limb(h + Offset(sign * 10, 0), Offset(140 + sign * 14, 150));
        limb(Offset(140 + sign * 14, 150), Offset(140 + sign * 19, 177));
        if (push) line(w, const Offset(238, 20));
      }
    } else if (id == 'leg-press' || id == 'leg-extension' || id == 'leg-curl') {
      final press = id == 'leg-press', curl = id == 'leg-curl';
      const h = Offset(104, 128);
      final s = Offset(press ? 66 : 101, press ? 90 : 68);
      bench(const Offset(65, 140), const Offset(136, 140));
      line(s + const Offset(-10, 0), h + const Offset(-10, 8), width: 8);
      head(s + const Offset(-5, -23));
      torso(s, h);
      final knee = Offset(
        press ? 145 + 18 * t : 151,
        press ? 90 + 19 * t : 130,
      );
      final ankle = press
          ? Offset(189 + 36 * t, 85 - 12 * t)
          : knee +
                Offset(
                  49 * math.sin((curl ? -0.8 : 1.35) * t),
                  47 * math.cos((curl ? -0.8 : 1.35) * t),
                );
      limb(h, knee, active: true, width: 20);
      limb(knee, ankle);
      line(ankle, ankle + const Offset(14, 0), color: grey, width: 9);
      if (press) {
        line(
          ankle + const Offset(9, -28),
          ankle + const Offset(22, 22),
          width: 8,
        );
        line(const Offset(162, 160), const Offset(260, 63), width: 5);
      } else {
        line(knee, ankle + const Offset(10, -3));
        canvas.drawCircle(
          ankle + const Offset(10, -3),
          9,
          Paint()..color = steel,
        );
      }
    } else if (id == 'barbell-squat' ||
        id == 'romanian-deadlift' ||
        id == 'standing-calf-machine') {
      final squat = id == 'barbell-squat',
          rdl = id == 'romanian-deadlift',
          calf = id == 'standing-calf-machine';
      if (squat || calf) {
        line(const Offset(67, 15), const Offset(67, 180), width: 5);
        line(const Offset(210, 15), const Offset(210, 180), width: 5);
      }
      final h = Offset(
        140 -
            (squat
                ? 25 * t
                : rdl
                ? 32 * t
                : 0),
        113 +
            (squat
                ? 24 * t
                : calf
                ? -9 * t
                : 0),
      );
      final s =
          h +
          Offset(
            rdl
                ? 55 * t
                : squat
                ? 18 * t
                : 0,
            -55 + (rdl ? 33 * t : 0),
          );
      final knee = Offset(
        146 +
            (squat
                ? 21 * t
                : rdl
                ? 2 * t
                : 0),
        147,
      );
      final ankle = Offset(146, 175 - (calf ? 9 * t : 0));
      head(s + const Offset(3, -23));
      torso(s, h);
      limb(h, knee, active: !calf, width: 21);
      limb(knee, ankle, active: calf);
      line(ankle, const Offset(169, 179), color: grey, width: 8);
      final w = rdl ? s + const Offset(5, 53) : s + const Offset(15, 0);
      limb(s, s + const Offset(17, 27));
      limb(s + const Offset(17, 27), w);
      if (!calf) weight(w);
    } else if (id == 'ab-crunch') {
      const h = Offset(138, 162);
      final s = Offset(75 + 12 * t, 161 - 31 * t);
      head(s + const Offset(-19, -7));
      torso(s, h, active: true);
      limb(h, const Offset(191, 113));
      limb(const Offset(191, 113), const Offset(214, 179));
      limb(s, s + const Offset(24, -18));
      limb(s + const Offset(24, -18), s + const Offset(-7, -17));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GymMotionPainter old) =>
      old.id != id || old.t != t || old.ink != ink;
}
