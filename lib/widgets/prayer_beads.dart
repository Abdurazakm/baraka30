import 'dart:math' as math;
import 'package:flutter/material.dart';

/// A full-width tap target. A left swipe advances once, regardless of distance.
class PrayerBeads extends StatefulWidget {
  final int taps;
  final int? goal;
  final String label, hint;
  final VoidCallback? count;

  const PrayerBeads({
    super.key,
    required this.taps,
    required this.goal,
    required this.label,
    required this.hint,
    required this.count,
  });

  @override
  State<PrayerBeads> createState() => _BeadsState();
}

class _BeadsState extends State<PrayerBeads> {
  double drag = 0;

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final complete = widget.count == null;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final quiet = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      enabled: !complete,
      liveRegion: complete,
      label: widget.label,
      onTap: widget.count,
      excludeSemantics: true,
      child: GestureDetector(
        key: const ValueKey('tasbih-add'),
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: complete ? null : (_) => drag = 0,
        onHorizontalDragUpdate: complete ? null : (e) => drag -= e.delta.dx,
        onHorizontalDragEnd: complete
            ? null
            : (_) {
                if (drag >= 42) widget.count?.call();
              },
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            customBorder: const CircleBorder(),
            splashColor: const Color(0x38ffffff),
            highlightColor: const Color(0x18ffffff),
            onTap: widget.count,
            child: Center(
              child: AspectRatio(
                aspectRatio: 1,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: goal == null ? 0.0 : widget.taps / goal),
                  duration: quiet
                      ? Duration.zero
                      : const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  builder: (_, progress, child) => CustomPaint(
                    painter: _BeadRing(progress, goal, dark),
                    child: child,
                  ),
                  child: _DialFace(
                    taps: widget.taps,
                    goal: goal,
                    hint: widget.hint,
                    complete: complete,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DialFace extends StatelessWidget {
  const _DialFace({
    required this.taps,
    required this.goal,
    required this.hint,
    required this.complete,
  });

  final int taps;
  final int? goal;
  final String hint;
  final bool complete;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final readout = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text.rich(
          TextSpan(
            text: '$taps',
            children: [
              if (goal != null && !complete)
                TextSpan(
                  text: ' / $goal',
                  style: const TextStyle(
                    color: Color(0xffc2e8dc),
                    fontSize: 32,
                    fontWeight: FontWeight.w500,
                  ),
                ),
            ],
          ),
          textDirection: TextDirection.ltr,
          style: const TextStyle(
            fontSize: 96,
            height: 1.1,
            color: Colors.white,
            fontWeight: FontWeight.w600,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              complete
                  ? Icons.check_circle_outline_rounded
                  : Icons.touch_app_outlined,
              size: 21,
              color: const Color(0xfff6dca0),
            ),
            const SizedBox(width: 7),
            Text(
              hint,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                color: Colors.white,
                fontSize: 17,
              ),
            ),
          ],
        ),
      ],
    );
    return FractionallySizedBox(
      widthFactor: .82,
      heightFactor: .82,
      child: Ink(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xff228879), Color(0xff0c5a50), Color(0xff063733)],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(
                0xff00392f,
              ).withValues(alpha: dark ? .45 : .22),
              blurRadius: 20,
              offset: const Offset(0, 9),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(7),
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0x33ffffff)),
            ),
            child: FractionallySizedBox(
              widthFactor: .78,
              heightFactor: .70,
              child: FittedBox(fit: BoxFit.scaleDown, child: readout),
            ),
          ),
        ),
      ),
    );
  }
}

/// The marker follows the current phrase. Long targets use a continuous arc
/// so individual beads never overlap. Free counting has no target to fill.
class _BeadRing extends CustomPainter {
  final double progress;
  final int? goal;
  final bool dark;
  const _BeadRing(this.progress, this.goal, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * .465;
    final ring = Rect.fromCircle(center: center, radius: radius);
    final filled = dark ? const Color(0xff70d6bf) : const Color(0xff0d7566);
    final track = dark ? const Color(0xff355551) : const Color(0xffc0dbd4);
    final paint = Paint()
      ..color = track
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * (goal == null ? .012 : .028);
    canvas.drawCircle(center, radius, paint);
    final count = goal;
    if (count == null) return;

    const top = -math.pi / 2;
    const turn = math.pi * 2;
    canvas.drawArc(ring, top, turn * progress, false, paint..color = filled);
    paint.style = PaintingStyle.fill;
    Offset point(double fraction) =>
        center + Offset.fromDirection(top + turn * fraction, radius);
    if (count >= 8 && count <= 48) {
      for (var i = 0; i < count; i++) {
        final fraction = i / count;
        canvas.drawCircle(
          point(fraction),
          radius * .037,
          paint..color = fraction < progress ? filled : track,
        );
      }
    }
    final bead = point(progress);
    canvas.drawCircle(bead, radius * .072, paint..color = filled);
    canvas.drawCircle(
      bead,
      radius * .048,
      paint..color = const Color(0xffffd885),
    );
  }

  @override
  bool shouldRepaint(_BeadRing old) =>
      progress != old.progress || goal != old.goal || dark != old.dark;
}
