import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:adhan/adhan.dart';
import '../services/prayer_schedule.dart';

enum SkyPhase { dawn, sunrise, day, afternoon, sunset, night }

SkyPhase skyPhase(DateTime now, PrayerTimes times, Daylight? daylight) {
  final rise = daylight?.sunrise ?? times.sunrise;
  final set = daylight?.sunset ?? times.maghrib;
  if (now.isBefore(times.fajr) || !now.isBefore(times.isha)) {
    return SkyPhase.night;
  }
  if (now.isBefore(rise)) return SkyPhase.dawn;
  if (now.isBefore(rise.add(const Duration(minutes: 45)))) {
    return SkyPhase.sunrise;
  }
  if (!now.isBefore(set.subtract(const Duration(minutes: 45)))) {
    return SkyPhase.sunset;
  }
  return now.isBefore(times.asr) ? SkyPhase.day : SkyPhase.afternoon;
}

class SkyPanel extends StatelessWidget {
  const SkyPanel({
    super.key,
    required this.child,
    required this.phase,
    this.dayFraction,
    this.compact = false,
  });
  final Widget child;
  final SkyPhase phase;
  final double? dayFraction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = switch (phase) {
      SkyPhase.dawn => const [0xff251c51, 0xff805eae, 0xffffbc97],
      SkyPhase.sunrise => const [0xff313963, 0xffd68571, 0xffffd889],
      SkyPhase.day => const [0xff064b65, 0xff1599af, 0xffbfe9d5],
      SkyPhase.afternoon => const [0xff114863, 0xff52869a, 0xffffca84],
      SkyPhase.sunset => const [0xff33234e, 0xffb45968, 0xffffb364],
      SkyPhase.night => const [0xff081934, 0xff224581, 0xff438ea4],
    };
    final reduced = MediaQuery.disableAnimationsOf(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(26),
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: reduced ? 1 : 0, end: 1),
          duration: reduced
              ? Duration.zero
              : const Duration(milliseconds: 1100),
          curve: Curves.easeOutCubic,
          builder: (_, intro, content) => CustomPaint(
            painter: _Horizon(phase, palette, dayFraction, intro, compact, rtl),
            child: content,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 10, 16, 18),
            child: SizedBox(
              width: double.infinity,
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Horizon extends CustomPainter {
  const _Horizon(
    this.phase,
    this.palette,
    this.fraction,
    this.intro,
    this.compact,
    this.rtl,
  );
  final bool compact, rtl;
  final SkyPhase phase;
  final List<int> palette;
  final double? fraction;
  final double intro;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width, h = size.height;
    canvas.save();
    if (rtl) {
      canvas.translate(w, 0);
      canvas.scale(-1, 1);
    }
    final paint = Paint();
    canvas.drawRect(
      rect,
      paint
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: palette.map(Color.new).toList(),
          stops: const [0, .54, .88],
        ).createShader(rect),
    );
    paint.shader = null;
    final night = phase == SkyPhase.night || phase == SkyPhase.dawn;
    final rng = math.Random(303);
    if (night) {
      for (int i = 0; i < 58; i++) {
        final center = Offset(w * rng.nextDouble(), h * .75 * rng.nextDouble());
        paint.color = Colors.white.withValues(
          alpha: (.2 + rng.nextDouble() * .65) * intro,
        );
        canvas.drawCircle(center, .45 + rng.nextDouble() * .8, paint);
        if (i % 10 == 0) {
          canvas.drawLine(
            center - const Offset(0, 3),
            center + const Offset(0, 3),
            paint,
          );
          canvas.drawLine(
            center - const Offset(2, 0),
            center + const Offset(2, 0),
            paint,
          );
        }
      }
    }
    final f = fraction ?? .5;
    final x = w - (night ? 58 : 84 - 46 * f);
    final y = night
        ? 45.0
        : (fraction == null
              ? h * .58
              : h * (.46 - .25 * math.sin(f * math.pi)));
    final orb = Offset(x, y + 14 * (1 - intro));
    final glow = Rect.fromCircle(center: orb, radius: 68);
    canvas.drawOval(
      glow,
      paint
        ..shader = const RadialGradient(
          colors: [Color(0x70ffdd93), Color(0x00ffda97)],
        ).createShader(glow),
    );
    paint
      ..shader = null
      ..color = const Color(0xffffe5a8);
    final disk = Path()..addOval(Rect.fromCircle(center: orb, radius: 18));
    if (night) {
      canvas.drawPath(
        Path.combine(
          PathOperation.difference,
          disk,
          Path()..addOval(
            Rect.fromCircle(center: orb + const Offset(7, -6), radius: 17),
          ),
        ),
        paint,
      );
    } else if (fraction != null) {
      canvas.drawPath(disk, paint);
      for (final dx in [-64.0, 26.0]) {
        final p = orb + Offset(dx, 14 + dx * .4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(p.dx, p.dy, 58, 3),
            const Radius.circular(4),
          ),
          paint..color = const Color(0x66ffffff),
        );
      }
    }
    // A layered cityscape with a dark foreground keeps the timetable legible.
    for (var layer = 0; layer < 2; layer++) {
      final path = Path()..moveTo(0, h);
      for (double x = 0; x <= w + 18; x += 18) {
        path.lineTo(x, h * (.77 + .09 * layer) - rng.nextDouble() * 24);
      }
      canvas.drawPath(
        path
          ..lineTo(w + 18, h)
          ..close(),
        paint
          ..color = layer == 0
              ? const Color(0x52444872)
              : const Color(0x98505678),
      );
    }
    canvas.save();
    canvas.translate(w, h);
    final scale = math.min(1.16, math.min(w / 334, h / 205));
    canvas.scale(scale);
    void tower(double x, double height) {
      final top = -height;
      canvas.drawPath(
        Path()
          ..moveTo(x - 5, 0)
          ..lineTo(x - 3, top + 17)
          ..lineTo(x - 6, top + 15)
          ..lineTo(x - 6, top + 12)
          ..lineTo(x - 3, top + 12)
          ..lineTo(x - 3, top + 2)
          ..lineTo(x, top - 9)
          ..lineTo(x + 3, top + 2)
          ..lineTo(x + 3, top + 12)
          ..lineTo(x + 6, top + 12)
          ..lineTo(x + 6, top + 15)
          ..lineTo(x + 3, top + 17)
          ..lineTo(x + 5, 0)
          ..close(),
        paint,
      );
      final ink = paint.color;
      canvas.drawRect(
        Rect.fromLTWH(x - 1.2, top + 4, 2.4, 6),
        paint..color = const Color(0xffffce84),
      );
      paint.color = ink;
    }

    void dome(double x, double base, double radius) {
      canvas.drawPath(
        Path()
          ..moveTo(x - radius, 0)
          ..lineTo(x - radius, base)
          ..cubicTo(
            x - radius,
            base - radius * .8,
            x - 7,
            base - radius * .67,
            x,
            base - radius * 1.22,
          )
          ..cubicTo(
            x + 7,
            base - radius * .67,
            x + radius,
            base - radius * .8,
            x + radius,
            base,
          )
          ..lineTo(x + radius, 0)
          ..close(),
        paint,
      );
      canvas.drawLine(
        Offset(x, base - radius * 1.34),
        Offset(x, base - radius),
        paint..strokeWidth = 1.5,
      );
    }

    paint.color = const Color(0xff203e60);
    tower(-113, 110);
    dome(-121, -29, 24);
    tower(-35, 105);
    paint.color = const Color(0xff0a213d);
    tower(-14, 141);
    tower(-99, 123);
    dome(-56, -55, 35);
    dome(-18, -37, 18);
    dome(-96, -36, 20);
    canvas.drawRect(const Rect.fromLTWH(-155, -25, 160, 25), paint);
    for (double x = -80; x <= -30; x += 10) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, -47, 4, 10),
          const Radius.circular(2),
        ),
        paint..color = const Color(0xffffcb7b),
      );
    }
    canvas.restore();
    canvas.drawRect(
      rect,
      paint
        ..shader = LinearGradient(
          colors: compact
              ? const [Color(0xff071c36), Color(0xf009243f), Color(0x99092039)]
              : const [Color(0xff071c36), Color(0xe509243f), Color(0x00092039)],
          stops: const [0, .47, .79],
        ).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Horizon old) =>
      phase != old.phase ||
      intro != old.intro ||
      fraction != old.fraction ||
      compact != old.compact ||
      rtl != old.rtl;
}
