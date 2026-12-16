import 'dart:math' as math;
import 'package:flutter/material.dart';

/// The skyline is decorative. It does not represent an archaeological site.
class SeerahLandscape extends StatelessWidget {
  const SeerahLandscape({
    super.key,
    required this.caption,
    required this.title,
    this.footer,
    this.evening = false,
  });
  final String caption, title;
  final Widget? footer;
  final bool evening;
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: evening
                ? const [Color(0xff12253c), Color(0xff245469)]
                : const [Color(0xff103649), Color(0xff126459)],
          ),
        ),
        child: CustomPaint(
          painter: _Ridges(
            evening,
            Directionality.of(context) == TextDirection.rtl,
          ),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(21, 20, 16, 48),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  caption,
                  style: const TextStyle(
                    fontSize: 12,
                    letterSpacing: .5,
                    fontWeight: FontWeight.w600,
                    color: Color(0xffffdfa1),
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 62),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 30,
                      height: 1.22,
                      fontFamily: 'Amiri',
                      color: Color(0xfffffbef),
                    ),
                  ),
                ),
                if (footer != null) ...[const SizedBox(height: 14), footer!],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Ridges extends CustomPainter {
  const _Ridges(this.night, this.rtl);
  final bool night, rtl;
  @override
  void paint(Canvas canvas, Size s) {
    if (rtl) {
      canvas.translate(s.width, 0);
      canvas.scale(-1, 1);
    }
    final pen = Paint();
    final sun = Offset(s.width - 47, s.height - 69);
    for (final r in [30.0, 37.0]) {
      canvas.drawCircle(
        sun,
        r,
        pen
          ..style = PaintingStyle.stroke
          ..color = const Color(0x40ffdf99),
      );
    }
    pen.style = PaintingStyle.fill;
    final disc = Path()..addOval(Rect.fromCircle(center: sun, radius: 23));
    canvas.drawPath(
      night
          ? Path.combine(
              PathOperation.difference,
              disc,
              Path()..addOval(
                Rect.fromCircle(center: sun + const Offset(-8, -6), radius: 21),
              ),
            )
          : disc,
      pen..color = const Color(0xffffd993),
    );
    for (int n = 0; n < 9; n++) {
      final x = s.width - 12 - (n * 47 % 75), y = 9 + (n * 13 % 33);
      canvas.drawCircle(
        Offset(x, y.toDouble()),
        n % 3 == 0 ? 1.3 : .7,
        pen..color = const Color(0xa5fff2d2),
      );
    }
    canvas.translate(0, s.height);
    canvas.scale(s.width / 400, math.min(1, s.height / 145));
    void ridge(int color, List<double> points) {
      final path = Path()..moveTo(0, 0);
      for (int i = 0; i < points.length; i += 2) {
        path.lineTo(points[i], -points[i + 1]);
      }
      canvas.drawPath(
        path
          ..lineTo(400, 0)
          ..close(),
        pen..color = Color(color),
      );
    }

    ridge(0xff37756b, [
      0,
      18,
      81,
      10,
      178,
      19,
      221,
      16,
      274,
      40,
      285,
      38,
      307,
      52,
      324,
      43,
      358,
      39,
      400,
      70,
    ]);
    ridge(0xff1d514d, [
      0,
      30,
      24,
      23,
      55,
      24,
      89,
      12,
      145,
      11,
      222,
      21,
      273,
      14,
      310,
      27,
      341,
      51,
      352,
      50,
      381,
      76,
      389,
      79,
      400,
      101,
    ]);
    ridge(0xff103c3d, [
      0,
      14,
      28,
      21,
      39,
      17,
      47,
      18,
      59,
      13,
      160,
      8,
      233,
      20,
      281,
      18,
      313,
      29,
      365,
      38,
      396,
      59,
      400,
      58,
    ]);
    ridge(0xff0a3033, [
      0,
      8,
      36,
      11,
      61,
      8,
      78,
      9,
      110,
      6,
      160,
      8,
      184,
      5,
      270,
      9,
      334,
      22,
      365,
      17,
      395,
      28,
      400,
      27,
    ]);
  }

  @override
  bool shouldRepaint(_Ridges old) => night != old.night || rtl != old.rtl;
}
