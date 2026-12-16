import 'dart:math' as math;
import 'package:flutter/material.dart';

// The horizontal axis measures elapsed daylight. Height is illustrative.
class SolarPath extends StatelessWidget {
  const SolarPath({
    super.key,
    required this.fraction,
    required this.night,
    required this.active,
    required this.twilight,
    required this.label,
  });

  final double? fraction;
  final bool night, active;
  final double twilight;
  final String label;

  @override
  Widget build(BuildContext context) {
    final animate = active && !MediaQuery.disableAnimationsOf(context);
    return Semantics(
      image: true,
      label: label,
      child: RepaintBoundary(
        child: SizedBox(
          height: 130,
          width: double.infinity,
          child: TweenAnimationBuilder<double>(
            key: ValueKey((active, night, fraction == null)),
            duration: animate
                ? const Duration(milliseconds: 1050)
                : Duration.zero,
            curve: Curves.easeOutCubic,
            tween: Tween(begin: animate ? 0.0 : 1.0, end: 1.0),
            builder: (_, reveal, child) => TweenAnimationBuilder<double>(
              duration: animate
                  ? const Duration(milliseconds: 800)
                  : Duration.zero,
              tween: Tween(end: fraction ?? 0.0),
              builder: (_, progress, child) => CustomPaint(
                painter: _Landscape(
                  fraction == null ? null : progress,
                  reveal,
                  night,
                  twilight,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Landscape extends CustomPainter {
  _Landscape(this.position, this.reveal, this.night, this.warmth);
  final double? position;
  final double reveal, warmth;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final horizon = h - 32;
    final inset = math.min(38.0, w * .105);
    Offset point(double t) => Offset(
      inset + (w - inset * 2) * t,
      horizon - 4 * t * (1 - t) * (horizon - 22),
    );
    final light = night
        ? const Color(0xffa1b3e6)
        : Color.lerp(const Color(0xff97d9ef), const Color(0xffffb575), warmth)!;
    final sky = night
        ? const Color(0xff384580)
        : Color.lerp(const Color(0xff347dc2), const Color(0xff995c93), warmth)!;
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [sky.withValues(alpha: 0), sky, light],
          stops: const [0, .45, .85],
        ).createShader(rect),
    );

    void glow(Offset center, double r, Color color) {
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: center, radius: r)),
      );
    }

    if (night) {
      for (var i = 0; i < 35; i++) {
        final o = Offset((i * .61803 % 1) * w, ((i * 67) % 80).toDouble() + 4);
        canvas.drawCircle(
          o,
          i % 4 == 0 ? 1.15 : .65,
          Paint()..color = Colors.white.withValues(alpha: .38 + .45 * reveal),
        );
      }
      final moon = Offset(w * .81, 25);
      glow(moon, 34, const Color(0x559bc3ff));
      Path disc(Offset o) =>
          Path()..addOval(Rect.fromCircle(center: o, radius: 12));
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          disc(moon),
          disc(moon + const Offset(6, -5)),
        ),
        Paint()..color = const Color(0xffffedbe),
      );
    } else {
      for (final (x, y, scale) in [
        (.05, 34.0, 1.0),
        (.79, 45.0, .73),
        (.16, 56.0, .46),
      ]) {
        final p = Offset(w * x - 6 * (1 - reveal), y);
        final cloud = Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(5, -7, 13, -5)
          ..cubicTo(17, -18, 35, -16, 38, -7)
          ..quadraticBezierTo(48, -9, 53, -3)
          ..quadraticBezierTo(61, -4, 68, 0)
          ..close();
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.scale(scale);
        canvas.drawPath(cloud, Paint()..color = const Color(0x38ffffff));
        canvas.restore();
      }
    }

    // Distant ridges, city silhouette and the mosque in the foreground.
    for (var layer = 0; layer < 2; layer++) {
      final path = Path()..moveTo(0, h);
      for (var i = 0; i <= 60; i++) {
        final t = i / 60;
        final v =
            math.sin(15 * t + layer * 3) * 5 +
            math.sin(38 * t) * 2 +
            math.cos(7 * t) * 6;
        path.lineTo(w * t, horizon + layer * 11 + v);
      }
      path
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..color = layer == 0
              ? const Color(0x55304178)
              : const Color(0x99536695),
      );
    }
    final ink = Paint()
      ..color = night ? const Color(0xff131f46) : const Color(0xff193663);
    final base = h - 10;
    final skyline = Path()
      ..moveTo(0, h)
      ..lineTo(0, base);
    for (var i = 0; i < 40; i++) {
      final top = base - (i * 17 % 9) - (i % 5 == 0 ? 4 : 0);
      skyline
        ..lineTo(w * i / 40, top)
        ..lineTo(w * (i + 1) / 40, top);
    }
    skyline
      ..lineTo(w, h)
      ..close();
    canvas.drawPath(skyline, ink);
    void dome(double x, double r) {
      final y = base - r * .72;
      final path = Path()
        ..moveTo(x - r, base)
        ..lineTo(x - r, y)
        ..cubicTo(x - r, y - r * .53, x - r * .5, y - r * .61, x, y - r * 1.07)
        ..cubicTo(x + r * .5, y - r * .61, x + r, y - r * .53, x + r, y)
        ..lineTo(x + r, base)
        ..close();
      canvas.drawPath(path, ink);
      canvas.drawLine(
        Offset(x, y - r),
        Offset(x, y - r - 5),
        ink..strokeWidth = 1.4,
      );
      canvas.drawCircle(Offset(x, y - r - 5), 1.3, ink);
    }

    final center = w * .5;
    for (final sign in [-1, 1]) {
      dome(center + sign * 22, 10);
      final x = center + sign * 37, y = base - 36;
      canvas.drawPath(
        Path()
          ..moveTo(x - 3, base)
          ..lineTo(x - 2, y)
          ..lineTo(x, y - 9)
          ..lineTo(x + 2, y)
          ..lineTo(x + 3, base)
          ..close(),
        ink,
      );
      canvas.drawRect(
        Rect.fromCenter(center: Offset(x, y + 8), width: 8, height: 2),
        ink,
      );
    }
    dome(center, 17);
    for (var i = -2; i <= 2; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(center + i * 5 - 1.2, base - 10, 2.4, 6),
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0xfffbd499),
      );
    }

    final path = Path()
      ..moveTo(inset, horizon)
      ..quadraticBezierTo(w / 2, 44 - horizon, w - inset, horizon);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8
      ..color = Colors.white.withValues(alpha: .48 + .38 * reveal);
    final metric = path.computeMetrics().first;
    for (double i = 0; i < metric.length; i += 9) {
      canvas.drawPath(metric.extractPath(i, i + 3.6), line);
    }
    for (final p in [point(0), point(1)]) {
      canvas.drawCircle(p, 5, Paint()..color = Colors.white);
      canvas.drawCircle(p, 2.8, ink);
    }
    if (position != null) {
      final t = position! * reveal;
      final sun = point(t);
      final trail = Path()
        ..moveTo(inset, horizon)
        ..quadraticBezierTo(
          inset + (w * .5 - inset) * t,
          horizon - (2 * horizon - 44) * t,
          sun.dx,
          sun.dy,
        );
      canvas.drawPath(
        trail,
        line
          ..strokeWidth = 2.8
          ..color = const Color(0xffffdc8d),
      );
      glow(sun, 39, const Color(0xcaffc15b));
      canvas.drawCircle(sun, 16, Paint()..color = const Color(0x55fff4bb));
      canvas.drawCircle(sun, 11.5, Paint()..color = const Color(0xfffffae2));
      canvas.drawCircle(sun, 9, Paint()..color = const Color(0xffffcf50));
    }
  }

  @override
  bool shouldRepaint(_Landscape old) =>
      old.position != position ||
      old.night != night ||
      old.reveal != reveal ||
      old.warmth != warmth;
}
