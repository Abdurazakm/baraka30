import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../services/qibla.dart';

const _gold = Color(0xffffd589);
const _mint = Color(0xff77f6c4);
const _radians = math.pi / 180;

/// Keep the compass face level so its screen angle equals the actual turn.
/// Only the raised case, needle and miniature Kaaba have depth.
class QiblaDial extends StatefulWidget {
  const QiblaDial({
    super.key,
    required this.bearing,
    required this.heading,
    required this.aligned,
  });

  final double? bearing;
  final double? heading;
  final bool aligned;

  @override
  State<QiblaDial> createState() => _QiblaDialState();
}

class _QiblaDialState extends State<QiblaDial> {
  late double rotation = widget.heading ?? 0;

  @override
  void didUpdateWidget(QiblaDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    final heading = widget.heading;
    if (heading == null || oldWidget.heading == null) {
      rotation = heading ?? 0;
    } else {
      rotation += bearingDelta(heading, rotation);
    }
  }

  @override
  Widget build(BuildContext context) {
    final live = widget.heading != null;
    return RepaintBoundary(
      child: TweenAnimationBuilder<double>(
        key: ValueKey(live),
        tween: Tween(end: rotation),
        duration: MediaQuery.disableAnimationsOf(context) || !live
            ? Duration.zero
            : const Duration(milliseconds: 100),
        builder: (context, heading, _) => CustomPaint(
          painter: _Instrument(widget.bearing, heading, live, widget.aligned),
          child: const AspectRatio(aspectRatio: 1),
        ),
      ),
    );
  }
}

class _Instrument extends CustomPainter {
  _Instrument(this.bearing, this.heading, this.live, this.aligned);
  final double? bearing;
  final double heading;
  final bool live, aligned;

  static const _steel = Color(0xffb2c9ec);
  static const _brass = SweepGradient(
    colors: [
      Color(0xff936334),
      Color(0xffffda94),
      Color(0xfffff7d7),
      Color(0xffae753e),
      Color(0xff714122),
      Color(0xffffeebc),
      Color(0xfff4bf70),
      Color(0xff936334),
    ],
  );

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.shortestSide / 360);
    final accent = aligned ? _mint : _gold;
    final paint = Paint();
    void disk(double r, Color color, {double dy = 0, Gradient? fill}) {
      final center = Offset(0, dy);
      canvas.drawCircle(
        center,
        r,
        paint
          ..color = color
          ..shader = fill?.createShader(
            Rect.fromCircle(center: center, radius: r),
          ),
      );
    }

    void ring(double r, Color color, [double stroke = 1]) {
      canvas.drawCircle(
        Offset.zero,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..color = color,
      );
    }

    // Machined outer lip, lower bevel and recessed sapphire face.
    canvas.drawCircle(
      const Offset(0, 10),
      164,
      Paint()
        ..color = const Color(0x99000616)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    disk(
      168,
      Colors.white,
      dy: 6,
      fill: const LinearGradient(
        colors: [
          Color(0xff51311f),
          Color(0xffbd844d),
          Color(0xff674127),
          Color(0xff382218),
          Color(0xffc48846),
          Color(0xff704528),
        ],
      ),
    );
    disk(169, Colors.white, fill: _brass);
    disk(166.5, const Color(0xff352838));
    disk(
      165,
      Colors.white,
      fill: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff425477), Color(0xff11182c), Color(0xff263855)],
      ),
    );
    disk(160, Colors.white, fill: _brass);
    disk(
      157,
      Colors.white,
      fill: const RadialGradient(
        colors: [
          Color(0xff255080),
          Color(0xff122b50),
          Color(0xff08182f),
          Color(0xff030b18),
        ],
        stops: [0, .62, .94, 1],
      ),
    );
    ring(163, const Color(0x5598b9f4), .6);
    ring(136, const Color(0x55476891));
    ring(103, const Color(0x99dbb77b), .75);
    ring(99, const Color(0x5587b0d7), .6);

    canvas.save();
    canvas.rotate(-heading * _radians);
    // Engraved eight-point rose and a scale with one tick per two degrees.
    for (var i = 0; i < 180; i++) {
      final major = i % 15 == 0;
      final mid = i % 5 == 0;
      canvas.drawLine(
        const Offset(0, -152),
        Offset(
          0,
          major
              ? -137
              : mid
              ? -142
              : -147,
        ),
        paint
          ..color = major
              ? _gold
              : mid
              ? _steel
              : const Color(0x998caacc)
          ..shader = null
          ..strokeWidth = major ? 2 : 1,
      );
      canvas.rotate(2 * _radians);
    }
    for (var i = 0; i < 16; i++) {
      final length = i.isEven ? 96.0 : 72.0;
      for (final side in [-1.0, 1.0]) {
        canvas.drawPath(
          Path()
            ..lineTo(12 * side, -41)
            ..lineTo(0, -length)
            ..close(),
          paint
            ..color = side < 0
                ? const Color(0x3376ace0)
                : const Color(0x1887bfff),
        );
      }
      canvas.rotate(math.pi / 8);
    }
    canvas.restore();

    const labels = [
      'N',
      '30',
      '60',
      'E',
      '120',
      '150',
      'S',
      '210',
      '240',
      'W',
      '300',
      '330',
    ];
    for (var i = 0; i < labels.length; i++) {
      final cardinal = i % 3 == 0;
      final angle = (i * 30 - heading) * _radians;
      final center = Offset(math.sin(angle), -math.cos(angle)) * 119;
      final label = TextPainter(
        text: TextSpan(
          text: labels[i],
          style: TextStyle(
            fontFamily: 'Roboto',
            color: i == 0
                ? _gold
                : cardinal
                ? Colors.white
                : _steel,
            fontSize: cardinal ? 20 : 12,
            fontWeight: cardinal ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, center - label.size.center(Offset.zero));
      label.dispose();
    }

    if (live) {
      canvas.drawPath(
        Path()
          ..moveTo(-10, -178)
          ..lineTo(10, -178)
          ..lineTo(0, -157)
          ..close(),
        paint..color = accent,
      );
    }
    if (bearing != null) {
      canvas.save();
      canvas.rotate((bearing! - heading) * _radians);
      // The luminous rim mark and the point are on the very same radial.
      final rim = Rect.fromCircle(center: Offset.zero, radius: 163);
      canvas.drawArc(
        rim,
        -math.pi / 2 - .14,
        .28,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 5
          ..color = accent,
      );
      canvas.drawCircle(const Offset(0, -163), 5, paint..color = accent);
      canvas.drawPath(
        Path()
          ..moveTo(0, -101)
          ..lineTo(-27, -49)
          ..lineTo(-12, -55)
          ..lineTo(0, 88)
          ..lineTo(12, -55)
          ..lineTo(27, -49)
          ..close(),
        Paint()
          ..color = Colors.black54
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      for (final side in [-1.0, 1.0]) {
        canvas.drawPath(
          Path()
            ..moveTo(0, 87)
            ..lineTo(14 * side, 10)
            ..lineTo(0, 10)
            ..close(),
          paint..color = side < 0 ? const Color(0xff4e729c) : _steel,
        );
        final half = Path()
          ..moveTo(0, -101)
          ..lineTo(27 * side, -49)
          ..lineTo(12 * side, -55)
          ..lineTo(8 * side, 0)
          ..lineTo(0, 0)
          ..close();
        canvas.drawPath(
          half,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: aligned
                  ? [side < 0 ? Colors.white : _mint, const Color(0xff119982)]
                  : side < 0
                  ? [const Color(0xfffff9d6), _gold, const Color(0xffce8636)]
                  : [_gold, const Color(0xffdc8c2d), const Color(0xff7f421c)],
            ).createShader(half.getBounds()),
        );
      }
      canvas.restore();
    }
    canvas.drawCircle(
      const Offset(0, 4),
      45,
      Paint()
        ..color = Colors.black54
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    disk(45, Colors.white, fill: _brass);
    disk(43, const Color(0xff0b192e));
    disk(
      41,
      Colors.white,
      fill: const RadialGradient(
        colors: [Color(0xff6984a8), Color(0xff20395a)],
      ),
    );
    if (aligned) ring(46, _mint, 2);
    _kaaba(canvas, heading);
  }

  // Orthographic projection. The viewer sees two cloth walls and the roof.
  // A small change of viewpoint as the phone turns reveals the door side.
  void _kaaba(Canvas canvas, double heading) {
    final yaw = (34 + 11 * math.sin(heading * _radians)) * _radians;
    final c = math.cos(yaw), s = math.sin(yaw);
    Offset point(double x, double z, double h) =>
        Offset(44 * (x * c - z * s), 14 * (z * c + x * s) - h * 43);

    canvas.drawOval(
      const Rect.fromLTWH(-30, 12, 60, 21),
      Paint()
        ..color = Colors.black54
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    final roof = Path()
      ..addPolygon([
        point(-.5, -.5, .5),
        point(.5, -.5, .5),
        point(.5, .5, .5),
        point(-.5, .5, .5),
      ], true);
    canvas.drawPath(roof, Paint()..color = const Color(0xff515660));
    canvas.drawPath(
      roof,
      Paint()
        ..color = const Color(0xffa6acb5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .9,
    );
    for (final front in [true, false]) {
      Offset wall(double u, double v) =>
          front ? point(u - .5, .5, .5 - v) : point(.5, .5 - u, .5 - v);
      void panel(
        double left,
        double top,
        double right,
        double bottom,
        Color color,
      ) {
        canvas.drawPath(
          Path()..addPolygon([
            wall(left, top),
            wall(right, top),
            wall(right, bottom),
            wall(left, bottom),
          ], true),
          Paint()..color = color,
        );
      }

      final gold = front ? _gold : const Color(0xffbf8743);
      panel(
        0,
        0,
        1,
        1,
        front ? const Color(0xff1d202a) : const Color(0xff080b13),
      );
      for (var i = 0; i < 12; i++) {
        panel(i / 12, 0, (i + .32) / 12, 1, const Color(0x0effffff));
      }
      panel(0, .16, 1, .24, gold);
      panel(0, .27, 1, .29, gold);
      for (var i = 0; i < 5; i++) {
        panel((i + .25) / 5, .34, (i + .7) / 5, .40, gold);
      }
      if (front) {
        panel(.62, .31, .9, .86, const Color(0xffcb954c));
        panel(.655, .36, .865, .82, const Color(0xff79502b));
        panel(.68, .4, .84, .8, _gold);
        panel(.75, .4, .77, .8, const Color(0xff996132));
      }
      panel(
        0,
        .94,
        1,
        1,
        front ? const Color(0xffebe2ce) : const Color(0xff968e81),
      );
    }
  }

  @override
  bool shouldRepaint(_Instrument old) =>
      bearing != old.bearing ||
      heading != old.heading ||
      live != old.live ||
      aligned != old.aligned;
}
