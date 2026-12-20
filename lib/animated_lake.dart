import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class AnimatedLake extends StatefulWidget {
  const AnimatedLake({super.key});
  @override
  State<AnimatedLake> createState() => _AnimatedLakeState();
}

class _AnimatedLakeState extends State<AnimatedLake>
    with SingleTickerProviderStateMixin {
  late final clock = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 15),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled) {
      clock.stop();
      if (MediaQuery.disableAnimationsOf(context)) clock.value = 0;
    } else if (!clock.isAnimating) {
      clock.repeat();
    }
  }

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 600 / 390,
    child: RepaintBoundary(
      child: CustomPaint(painter: _Lake(clock), willChange: clock.isAnimating),
    ),
  );
}

class _Lake extends CustomPainter {
  _Lake(this.time) : super(repaint: time);
  final Animation<double> time;
  static const tau = math.pi * 2;
  static const palettes = [
    [
      0xff101538,
      0xff653176,
      0xffff6766,
      0xffffd990,
      0xff3d235e,
      0xff271d4e,
      0xff101533,
    ],
    [
      0xff050d2e,
      0xff10487f,
      0xff00c8cb,
      0xffa4fff3,
      0xff185888,
      0xff10355f,
      0xff081c39,
    ],
    [
      0xff201451,
      0xff833ab4,
      0xffff4888,
      0xffffb557,
      0xff692992,
      0xff411e70,
      0xff21164a,
    ],
  ];
  @override
  bool shouldRepaint(_Lake old) => old.time != time;

  @override
  void paint(Canvas c, Size size) {
    final t = time.value;
    final angle = t * tau;
    final step = 3 * t, index = step.floor() % 3, next = (index + 1) % 3;
    final phase = step % 1;
    final blend = Curves.easeInOutCubic.transform(
      ((phase - .66) / .34).clamp(0, 1),
    );
    Color tone(int i) =>
        Color.lerp(Color(palettes[index][i]), Color(palettes[next][i]), blend)!;
    final ink = Paint();
    c.save();
    c.scale(size.width / 600, size.height / 390);
    const frame = Rect.fromLTWH(0, 0, 600, 390);
    c.clipRRect(
      RRect.fromRectAndRadius(frame, const Radius.circular(38)),
      doAntiAlias: true,
    );
    void gradient(Rect rect, List<Color> colors) {
      ink.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ).createShader(rect);
      c.drawRect(rect, ink);
      ink.shader = null;
    }

    gradient(const Rect.fromLTWH(0, 0, 600, 276), [
      tone(0),
      tone(1),
      tone(2),
      tone(3),
    ]);
    final drift = math.sin(angle);
    final centre = Offset(300, 173 + 6 * math.cos(3 * angle));
    for (int i = 4; i >= 1; i--) {
      c.drawCircle(
        centre,
        72 + 36.0 * i + 7 * math.sin(3 * angle - i * .5),
        ink..color = tone(3).withValues(alpha: .085),
      );
    }
    for (int i = 0; i < 69; i++) {
      final x = (37 + i * 137.51 + 10 * drift) % 600,
          y = 10 + (i * 53.61) % 154;
      final r = 1.15 + .72 * math.sin(i + angle * (i % 4 + 1));
      ink.color = Colors.white.withValues(alpha: .34 + .28 * r);
      c.drawCircle(Offset(x, y), r, ink);
      if (i % 11 == 0) {
        c.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: 2, height: 10 * r),
          ink,
        );
        c.drawOval(
          Rect.fromCenter(center: Offset(x, y), width: 8 * r, height: 2),
          ink,
        );
      }
    }
    final flight = (phase - .07) / .32;
    if (flight > 0 && flight < 1) {
      final head = Offset(540 - 202 * flight, 10 + 90 * flight);
      final tail = head + const Offset(82, -36);
      ink
        ..strokeWidth = 2
        ..shader = LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [
            Colors.transparent,
            Colors.white.withValues(alpha: math.sin(flight * math.pi)),
          ],
        ).createShader(Rect.fromPoints(head, tail));
      c.drawLine(tail, head, ink);
      ink.shader = null;
    }

    // Peaks move at different speeds to give depth to the valley.
    void shape(List<Offset> points, Color color) {
      c.drawPath(Path()..addPolygon(points, true), ink..color = color);
    }

    for (final flip in [false, true]) {
      c.save();
      if (flip) {
        c.translate(600, 0);
        c.scale(-1, 1);
      }
      final motion = flip ? -drift : drift;
      c.translate(motion * 10, 0);
      final peak = Offset(flip ? 115 : 144, flip ? 127 : 151);
      shape([
        const Offset(-20, 114),
        const Offset(66, 195),
        peak,
        const Offset(213, 215),
        const Offset(245, 204),
        const Offset(342, 274),
        const Offset(-20, 274),
      ], tone(4));
      shape([
        peak,
        peak + const Offset(69, 64),
        peak + const Offset(15, 26),
        peak + const Offset(-6, 40),
        peak + const Offset(-3, 18),
        peak + const Offset(-34, 29),
      ], tone(3).withValues(alpha: .84));
      shape([
        peak,
        peak + const Offset(-34, 29),
        const Offset(72, 249),
        const Offset(171, 247),
      ], tone(0).withValues(alpha: .26));
      c.translate(motion * 10, 0);
      shape([
        const Offset(-32, 142),
        const Offset(81, 226),
        const Offset(118, 208),
        const Offset(181, 247),
        const Offset(207, 239),
        const Offset(315, 274),
        const Offset(-32, 274),
      ], tone(5));
      c.restore();
    }
    gradient(const Rect.fromLTWH(0, 273, 600, 117), [
      tone(2),
      tone(5),
      tone(0),
    ]);
    for (int i = 0; i < 82; i++) {
      final depth = (i / 82 + t * 2) % 1;
      final y = 273 + 118 * depth * depth;
      final x =
          300 + math.sin(i * 42.1) * depth * 96 + math.sin(angle * 5 + i) * 9;
      ink.color = tone(3)
          .withValues(alpha: (1 - depth) * (.39 + .22 * math.sin(i)));
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x, y),
            width: 26 + 62 * (1 - depth) + 22 * math.cos(i + 3 * angle),
            height: 1.6 + depth * 2,
          ),
          const Radius.circular(2),
        ),
        ink,
      );
    }
    for (final flip in [false, true]) {
      c.save();
      if (flip) {
        c.translate(600, 0);
        c.scale(-1, 1);
      }
      c.translate((flip ? -1 : 1) * drift * 25, 0);
      final night = Color.lerp(tone(6), Colors.black, .38)!;
      for (int layer = 0; layer < 2; layer++) {
        final tree = layer == 0 ? tone(6) : night;
        final base = layer == 0 ? 271.0 : 321.0;
        final width = layer == 0 ? 224.0 : 156.0;
        shape([
          Offset(-40, base - 55),
          Offset(width, base),
          Offset(width + 42, base + 12),
          Offset(-40, base + 12),
        ], tree);
        for (int i = 0; i < 15; i++) {
          final x = width - i * 16;
          final h =
              (18 + i * (layer == 0 ? 6 : 11)) *
              (1 + .36 * math.sin(i * 4.4 + (flip ? 2 : 0)));
          final y = base - i * 1.6 + 4;
          for (int b = 0; b < 3; b++) {
            final v = y - h + b * h * .24, w = h * (.12 + .038 * b);
            shape([
              Offset(x, v),
              Offset(x - w, v + .55 * h),
              Offset(x + w, v + .55 * h),
            ], tree);
          }
        }
      }
      shape(const [
        Offset(-40, 279),
        Offset(106, 289),
        Offset(63, 301),
        Offset(178, 331),
        Offset(124, 345),
        Offset(320, 394),
        Offset(-40, 394),
      ], night);
      c.restore();
    }
    final swap = Curves.easeInOutCubic.transform(
      ((phase - .72) / .28).clamp(0, 1),
    );
    for (final incoming in [false, true]) {
      final shift = incoming ? 1 - swap : -swap;
      if (shift.abs() >= 1) continue;
      c.save();
      c.translate(
        300 + 378 * shift,
        158 + 7 * math.sin(3 * angle) - 44 * shift.abs(),
      );
      c.rotate(shift * .65 + .034 * math.sin(6 * angle));
      c.scale(1 - .48 * shift.abs());
      icon(c, incoming ? next : index);
      c.restore();
    }
    c.restore();
  }

  void icon(Canvas c, int platform) {
    final youtube = platform == 0;
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: youtube ? 158 : 132,
      height: youtube ? 112 : 132,
    );
    final tile = RRect.fromRectAndRadius(
      rect,
      Radius.circular(youtube ? 30 : 37),
    );
    c.drawShadow(Path()..addRRect(tile), const Color(0xbb180622), 14, true);
    final paint = Paint();
    final fill = switch (platform) {
      0 => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xffff4447), Color(0xffff002b), Color(0xffda0023)],
      ),
      1 => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff222339), Color(0xff03040b)],
      ),
      _ => const RadialGradient(
        center: Alignment(-.7, 1),
        radius: 1.28,
        colors: [
          Color(0xffffe576),
          Color(0xffff6e27),
          Color(0xfff11c74),
          Color(0xff9f24d1),
          Color(0xff514cd5),
        ],
      ),
    };
    c.drawRRect(tile, paint..shader = fill.createShader(rect));
    paint
      ..shader = null
      ..color = Colors.white24
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    c.drawRRect(tile.deflate(1), paint);
    paint
      ..style = PaintingStyle.fill
      ..color = Colors.white;
    if (youtube) {
      c.drawPath(
        Path()
          ..moveTo(-18, -28)
          ..lineTo(31, 0)
          ..lineTo(-18, 28)
          ..close(),
        paint,
      );
    } else if (platform == 1) {
      final note = Path()
        ..moveTo(0, -45)
        ..lineTo(17, -45)
        ..quadraticBezierTo(19, -24, 40, -23)
        ..lineTo(40, -6)
        ..quadraticBezierTo(26, -6, 17, -14)
        ..lineTo(17, 17)
        ..cubicTo(17, 54, -38, 55, -38, 18)
        ..cubicTo(-38, 1, -24, -12, -6, -9)
        ..lineTo(-6, 8)
        ..cubicTo(-23, 3, -27, 28, -11, 28)
        ..quadraticBezierTo(0, 28, 0, 17)
        ..close();
      c.drawPath(
        note.shift(const Offset(-4, -4)),
        paint..color = const Color(0xff25f4ee),
      );
      c.drawPath(
        note.shift(const Offset(4, 4)),
        paint..color = const Color(0xfffe2c55),
      );
      c.drawPath(note, paint..color = Colors.white);
    } else {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9;
      c.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTRB(-42, -42, 42, 42),
          const Radius.circular(24),
        ),
        paint,
      );
      c.drawCircle(Offset.zero, 20, paint);
      c.drawCircle(
        const Offset(23, -23),
        5.7,
        paint..style = PaintingStyle.fill,
      );
    }
  }
}
