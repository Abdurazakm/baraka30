import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/qibla.dart';

/// The top edge of the screen is the reference, even in RTL layouts.
class PrayerMat extends StatefulWidget {
  const PrayerMat({super.key, required this.turn, this.aligned = false});
  final double? turn;
  final bool aligned;

  @override
  State<PrayerMat> createState() => _MatState();
}

class _MatState extends State<PrayerMat> {
  late double angle = widget.turn ?? 0;
  @override
  void didUpdateWidget(PrayerMat oldWidget) {
    super.didUpdateWidget(oldWidget);
    angle = oldWidget.turn == null || widget.turn == null
        ? widget.turn ?? 0
        : angle + bearingDelta(widget.turn!, angle);
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: TweenAnimationBuilder<double>(
      key: ValueKey(widget.turn != null),
      tween: Tween(end: angle),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 105),
      builder: (_, value, child) => CustomPaint(
        painter: _MatFace(widget.turn == null ? null : value, widget.aligned),
        child: const AspectRatio(aspectRatio: 1),
      ),
    ),
  );
}

class _MatFace extends CustomPainter {
  const _MatFace(this.angle, this.aligned);
  final double? angle;
  final bool aligned;
  static const gold = Color(0xffffd58a);
  static const pale = Color(0xffffedba);
  static const mint = Color(0xff77f6c4);
  static const rad = math.pi / 180;
  static const tau = math.pi * 2;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 360);
    final accent = aligned ? mint : gold;
    final p = Paint();
    void line(Offset a, Offset b, Color color, double width) {
      canvas.drawLine(
        a,
        b,
        p
          ..color = color
          ..strokeWidth = width,
      );
    }

    void outline(Path path, Color c, double width) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..color = c,
      );
    }

    void star(double x, double y, double r, Color color) {
      final points = List<Offset>.generate(16, (i) {
        final t = tau * i / 16;
        final d = i.isEven ? r : r * .55;
        return Offset(x + d * math.sin(t), y + d * math.cos(t));
      });
      canvas.drawPath(Path()..addPolygon(points, true), p..color = color);
    }

    final circle = Rect.fromCircle(center: Offset.zero, radius: 161);
    canvas.drawCircle(
      const Offset(0, 5),
      164,
      Paint()
        ..color = Colors.black45
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    canvas.drawCircle(
      Offset.zero,
      165,
      Paint()
        ..shader = const SweepGradient(
          colors: [
            Color(0xff9f6532),
            pale,
            Color(0xff795028),
            gold,
            pale,
            Color(0xff9f6532),
          ],
        ).createShader(circle),
    );
    canvas.drawCircle(
      Offset.zero,
      162,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xff244768), Color(0xff0d2342), Color(0xff06152e)],
        ).createShader(circle),
    );
    outline(Path()..addOval(circle.deflate(22)), const Color(0x5581acd3), 1);
    canvas.save();
    for (int i = 0; i < 120; i++) {
      line(
        const Offset(0, -156),
        Offset(0, i % 10 == 0 ? -143 : -151),
        i % 10 == 0 ? gold : const Color(0x8899bbd9),
        i % 10 == 0 ? 2 : 1,
      );
      canvas.rotate(tau / 120);
    }
    canvas.restore();
    if (angle == null) {
      star(0, 0, 62, const Color(0x559bc8eb));
      star(0, 0, 46, const Color(0xff0d2342));
      star(0, 0, 18, gold);
      return;
    }
    final turn = bearingDelta(angle!, 0) * rad;
    canvas.drawArc(
      circle.deflate(12),
      -math.pi / 2,
      turn,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = accent
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 4,
    );
    canvas.drawPath(
      Path()
        ..moveTo(-9, -177)
        ..lineTo(9, -177)
        ..lineTo(0, -160)
        ..close(),
      p..color = accent,
    );
    canvas.rotate(turn);
    const rug = Rect.fromLTRB(-62, -104, 62, 104);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rug.shift(const Offset(1, 6)),
        const Radius.circular(5),
      ),
      Paint()
        ..color = Colors.black87
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    for (final sign in [-1.0, 1.0]) {
      for (var n = -19; n <= 19; n++) {
        final x = n * 3.0;
        line(
          Offset(x, 102 * sign),
          Offset(x + math.cos(n), sign * (n.isEven ? 113 : 110)),
          n.isEven ? pale : gold,
          1.5,
        );
      }
    }
    canvas.drawRect(
      rug,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xff014745),
            Color(0xff128170),
            Color(0xff075653),
            Color(0xff013538),
          ],
        ).createShader(rug),
    );
    for (int y = -100; y <= 100; y += 3) {
      line(
        Offset(-61, y.toDouble()),
        Offset(61, y.toDouble()),
        const Color(0x0dffffff),
        .55,
      );
    }
    for (final d in [1.0, 4.0, 13.0, 16.0]) {
      outline(
        Path()..addRect(rug.deflate(d)),
        gold,
        d == 1 || d == 13 ? 1.6 : .65,
      );
    }
    for (final sign in [-1.0, 1.0]) {
      for (int i = -10; i <= 10; i++) {
        star(sign * 53, i * 9.0, 3.6, i.isEven ? pale : gold);
      }
      for (int i = -5; i <= 5; i++) {
        star(i * 9.0, sign * 95, 3.6, pale);
      }
    }
    final arch = Path()
      ..moveTo(-37, 79)
      ..lineTo(-37, -37)
      ..cubicTo(-37, -63, -14, -61, 0, -81)
      ..cubicTo(14, -61, 37, -63, 37, -37)
      ..lineTo(37, 79)
      ..close();
    canvas.drawPath(arch, p..color = const Color(0xff064548));
    outline(arch, gold, 2);
    for (final x in [-36.0, 36.0]) {
      star(x, -37, 5.5, pale);
      star(x, 71, 5.5, pale);
      star(x, -73, 5, gold);
    }
    line(const Offset(0, -76), const Offset(0, -54), gold, 1);
    star(0, -47, 9, pale);
    star(0, 12, 31, gold);
    star(0, 12, 27, const Color(0xff126f64));
    star(0, 12, 16, pale);
    star(0, 12, 11, const Color(0xff065254));
    star(0, 12, 5, gold);
    for (final y in [53.0, 65.0]) {
      star(0, y, 4, gold);
    }
    canvas.drawPath(
      Path()
        ..moveTo(0, -153)
        ..lineTo(-12, -123)
        ..lineTo(0, -129)
        ..lineTo(12, -123)
        ..close(),
      p..color = accent,
    );
  }

  @override
  bool shouldRepaint(_MatFace old) =>
      old.angle != angle || old.aligned != aligned;
}
