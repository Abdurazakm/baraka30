import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A still night sky behind the compass, with the horizon below the dial.
class QiblaSky extends CustomPainter {
  const QiblaSky();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final paint = Paint();
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawRect(
      rect,
      paint
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xff07132c),
            Color(0xff143665),
            Color(0xff38659b),
            Color(0xffd59475),
            Color(0xff0a1932),
          ],
          stops: [0, .52, .8, .99, 1],
        ).createShader(rect),
    );
    paint.shader = null;
    final random = math.Random(30);
    for (var i = 0; i < 145; i++) {
      final p = Offset(random.nextDouble() * w, random.nextDouble() * h * .86);
      final r = .3 + random.nextDouble() * .95;
      paint.color = Colors.white.withValues(
        alpha: random.nextDouble() * .55 + .14,
      );
      canvas.drawCircle(p, r, paint);
      if (i % 11 == 0) {
        paint.strokeWidth = .65;
        canvas.drawLine(p - const Offset(0, 4), p + const Offset(0, 4), paint);
        canvas.drawLine(p - const Offset(3, 0), p + const Offset(3, 0), paint);
      }
    }
    canvas.translate(0, h);
    final scale = math.min(w / 400, h / 430);
    canvas.scale(scale);
    final width = w / scale;
    void block(double x, double y, double radius, double height) => canvas
        .drawRect(Rect.fromLTWH(x - radius, -y, 2 * radius, height), paint);
    void dome(double x, double y, double radius) {
      block(x, y, radius, y);
      canvas.drawPath(
        Path()
          ..moveTo(x - radius, -y)
          ..cubicTo(
            x - radius,
            -y - radius * .7,
            x - radius * .3,
            -y - radius * .7,
            x,
            -y - radius,
          )
          ..cubicTo(
            x + radius * .3,
            -y - radius * .7,
            x + radius,
            -y - radius * .7,
            x + radius,
            -y,
          )
          ..close(),
        paint,
      );
      block(x, y + radius + 7, .65, 10);
      canvas.drawCircle(Offset(x, -y - radius - 3), 1.6, paint);
    }

    void tower(double x, double height) {
      block(x, height - 35, 4, height - 35);
      block(x, height - 18, 2.8, 22);
      for (final y in [height - 36, height - 19]) {
        block(x, y, 5.5, 3);
        block(x, y + 1, 6.5, 1);
      }
      canvas.drawPath(
        Path()
          ..moveTo(x - 4, 20 - height)
          ..lineTo(x, -height)
          ..lineTo(x + 4, 20 - height)
          ..close(),
        paint,
      );
      block(x, height + 6, .6, 10);
    }

    paint.color = const Color(0xff294675);
    for (double x = 0; x < width + 30; x += 25) {
      block(x, 25 + random.nextDouble() * 32, 14, 60);
    }
    dome(15, 65, 37);
    tower(49, 124);
    dome(width - 48, 48, 25);
    tower(width - 10, 162);
    paint.color = const Color(0xff142d53);
    tower(15, 163);
    dome(58, 37, 31);
    tower(width - 51, 112);
    dome(width - 8, 56, 38);
    paint.color = const Color(0xff0a1932);
    for (double x = 0; x < width + 20; x += 22) {
      dome(x, 13, 11);
    }
    canvas.drawRect(Rect.fromLTWH(0, -10, width, 11), paint);
    for (double x = 0; x < width; x += 11) {
      paint.color = random.nextBool()
          ? const Color(0xffdfaa73)
          : const Color(0xff325078);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 1.5, -12, 3, 6),
          const Radius.circular(2),
        ),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(QiblaSky oldDelegate) => false;
}
