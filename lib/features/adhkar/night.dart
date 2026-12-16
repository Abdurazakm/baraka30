import 'package:baraka30/services/interface_text.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../screens/hadith_reader.dart';
import 'reader_tools.dart';

ThemeData nightTheme(BuildContext context, SharedPreferences prefs) {
  final base = Theme.of(context);
  if (prefs.getBool('adhkar.sleepDark') == true) {
    return ReadingPaper.black.apply(base);
  }
  return ReadingPaper.current(prefs).apply(base);
}

class NightSky extends StatefulWidget {
  const NightSky({super.key});
  @override
  State<NightSky> createState() => _Sky();
}

class _Sky extends State<NightSky> with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 7),
  );
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context) ||
        MediaQuery.accessibleNavigationOf(context)) {
      controller.stop();
    } else if (!controller.isAnimating && !controller.isCompleted) {
      controller.forward();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 90,
        width: double.infinity,
        child: CustomPaint(painter: _Stars(controller)),
      ),
    ),
  );
}

class _Stars extends CustomPainter {
  final Animation<double> phase;
  _Stars(this.phase) : super(repaint: phase);
  @override
  bool shouldRepaint(_Stars oldDelegate) => oldDelegate.phase != phase;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final p = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xff111733), Color(0xff51467d)],
      ).createShader(rect);
    canvas.drawRect(rect, p);
    p.shader = null;
    for (int i = 0; i < 42; i++) {
      final center = Offset(
        (i * 83.67 + 21) % size.width,
        (i * 27.4 + 11) % (size.height * .79),
      );
      final k = .5 + .5 * math.sin(i * 1.83 + phase.value * math.pi * 4);
      canvas.drawCircle(
        center,
        .65 + k,
        p
          ..color = Color.lerp(
            const Color(0x55eeeaff),
            const Color(0xffffefbe),
            k,
          )!,
      );
    }
    final moon = Offset(
      size.width * .72,
      size.height * (.4 - .07 * phase.value),
    );
    canvas.drawCircle(moon, 26, p..color = const Color(0x20ffe6ac));
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: moon, radius: 19)),
        Path()..addOval(
          Rect.fromCircle(center: moon + const Offset(8, -6), radius: 16),
        ),
      ),
      p..color = const Color(0xffffe6ac),
    );
    for (int i = 0; i < 2; i++) {
      final h = size.height, w = size.width;
      canvas.drawPath(
        Path()
          ..moveTo(0, h)
          ..lineTo(0, h * (.74 + i * .13))
          ..quadraticBezierTo(w * .26, h * (.38 + i * .36), w * .62, h * .85)
          ..quadraticBezierTo(
            w * .8,
            h * (.96 - i * .13),
            w,
            h * (.62 + i * .22),
          )
          ..lineTo(w, h)
          ..close(),
        p..color = i == 0 ? const Color(0xff363369) : const Color(0xff171d42),
      );
    }
  }
}

// The checklist is personal. Group late-night use with the same evening until 4 am.
String bedtimeKey(DateTime now) {
  final local = now.toLocal();
  return DateTime(
    local.year,
    local.month,
    local.day - (local.hour < 4 ? 1 : 0),
  ).toIso8601String().split('T').first;
}

class BedtimeChecklist extends StatefulWidget {
  const BedtimeChecklist(this.prefs, {super.key});
  final SharedPreferences prefs;
  @override
  State<BedtimeChecklist> createState() => _Checklist();
}

class _Checklist extends State<BedtimeChecklist> {
  static const items = [
    ('Make wudu before sleep', 247),
    ('Recite Al-Ikhlas, Al-Falaq and An-Nas', 4810),
    ('Remember Allah before sleeping', 3547),
    ('Lie on your right side', 247),
  ];
  @override
  Widget build(BuildContext context) {
    final day = bedtimeKey(DateTime.now());
    bool done(int i) => widget.prefs.getString('adhkar.bed.$i') == day;
    final count = items.indexed.where((x) => done(x.$1)).length;
    return Card(
      child: ExpansionTile(
        key: const PageStorageKey('adhkar.bed.checklist.expanded'),
        leading: const Icon(Icons.bedtime_outlined),
        title: Text(interfaceText(context, "Bedtime checklist")),
        subtitle: Text(
          interfaceText(context, "{v0} of {v1} · Optional", [
            count,
            items.length,
          ]),
        ),
        children: [
          Padding(
            padding: EdgeInsets.all(12),
            child: Text(
              interfaceText(
                context,
                "Personal checklist · Resets at 4 am on this device. Tap a reference for the full report. Independent review pending.",
              ),
            ),
          ),
          for (final (i, item) in items.indexed)
            Padding(
              padding: const EdgeInsetsDirectional.only(
                start: 10,
                end: 10,
                bottom: 8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.$1),
                    value: done(i),
                    onChanged: (value) async {
                      final ok = await widget.prefs.setString(
                        'adhkar.bed.$i',
                        value == true ? bedtimeKey(DateTime.now()) : '',
                      );
                      if (!mounted) return;
                      setState(() {});
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              interfaceText(
                                context,
                                "Could not save checklist.",
                              ),
                            ),
                          ),
                        );
                      }
                    },
                  ),
                  TextButton(
                    onPressed: () => openHadithByReference(
                      context,
                      widget.prefs,
                      '0:${item.$2}',
                    ),
                    child: Text(
                      interfaceText(
                        context,
                        "Sahih al-Bukhari · App edition #{v0}",
                        [item.$2],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
