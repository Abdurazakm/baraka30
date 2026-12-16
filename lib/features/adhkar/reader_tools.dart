import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ReadingPaper {
  app('App theme', null, null),
  white('White', Color(0xffffffff), Color(0xff1a2940)),
  cream('Warm paper', Color(0xfffff5e2), Color(0xff372916)),
  green('Soft green', Color(0xffe8f4eb), Color(0xff17392b)),
  black('AMOLED', Color(0xff000000), Color(0xfff3f4f8));

  const ReadingPaper(this.label, this.page, this.ink);
  final String label;
  final Color? page, ink;
  static ReadingPaper current(SharedPreferences prefs) =>
      values
          .where((v) => v.name == prefs.getString('adhkar.paper'))
          .firstOrNull ??
      app;

  ThemeData apply(ThemeData base) {
    if (this == app) return base;
    final dark = this == black;
    final scheme =
        ColorScheme.fromSeed(
          seedColor: this == green
              ? const Color(0xff116346)
              : this == cream
              ? const Color(0xff805026)
              : const Color(0xff254fb3),
          brightness: dark ? Brightness.dark : Brightness.light,
        ).copyWith(
          surface: page,
          surfaceContainerLow: page,
          surfaceContainer: page,
          surfaceContainerLowest: page,
          onSurface: ink,
        );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: page,
      cardColor: page,
      textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink),
      cardTheme: base.cardTheme.copyWith(
        color: page,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: page,
        foregroundColor: ink,
        scrolledUnderElevation: 0,
      ),
    );
  }
}

class ReadingPapers extends StatelessWidget {
  const ReadingPapers({super.key, required this.prefs, required this.update});
  final SharedPreferences prefs;
  final ValueChanged<Future<bool>> update;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        interfaceText(context, "Reading background"),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: 6),
      Wrap(
        spacing: 8,
        children: [
          for (final p in ReadingPaper.values)
            ChoiceChip(
              avatar: CircleAvatar(
                backgroundColor:
                    p.page ?? Theme.of(context).colorScheme.surface,
                child: Icon(
                  Icons.text_fields,
                  size: 15,
                  color: p.ink ?? Theme.of(context).colorScheme.onSurface,
                ),
              ),
              label: Text(interfaceText(context, p.label)),
              selected: ReadingPaper.current(prefs) == p,
              onSelected: (_) =>
                  update(prefs.setString('adhkar.paper', p.name)),
            ),
        ],
      ),
    ],
  );
}

/// Listen to raw pointers so a one-finger drag can still scroll or select text.
class PinchReading extends StatefulWidget {
  const PinchReading({
    super.key,
    required this.size,
    required this.onScale,
    required this.onEnd,
    required this.child,
  });
  final double size;
  final ValueChanged<double> onScale;
  final VoidCallback onEnd;
  final Widget child;
  @override
  State<PinchReading> createState() => _PinchReadingState();
}

class _PinchReadingState extends State<PinchReading> {
  final points = <int, Offset>{};
  double start = 0, original = 0;
  double get distance => (points.values.first - points.values.last).distance;
  void up(PointerEvent e) {
    final gesture = points.length == 2 && start > 0;
    points.remove(e.pointer);
    if (gesture) {
      start = 0;
      widget.onEnd();
    }
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (e) {
      if (points.length >= 2) return;
      points[e.pointer] = e.position;
      if (points.length == 2) {
        start = distance;
        original = widget.size;
      }
    },
    onPointerMove: (e) {
      if (!points.containsKey(e.pointer)) return;
      points[e.pointer] = e.position;
      if (points.length == 2 && start > 0) {
        final size =
            (original * distance / start / 2).round().clamp(11, 22) * 2.0;
        widget.onScale(size);
      }
    },
    onPointerUp: up,
    onPointerCancel: up,
    child: widget.child,
  );
}

/// Only the practice view masks words. Copying and sharing use the source item.
class RecallPractice extends StatefulWidget {
  const RecallPractice({super.key, required this.arabic, required this.style});
  final String arabic;
  final TextStyle style;
  @override
  State<RecallPractice> createState() => _RecallState();
}

class _RecallState extends State<RecallPractice> {
  late final words = RegExp(r'\S+').allMatches(widget.arabic).toList();
  late int hidden = (words.length / 3).ceil();
  @override
  Widget build(BuildContext context) {
    final visible = words.length - hidden;
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          interfaceText(context, "Memory practice · {v0} hidden", [hidden]),
          style: Theme.of(context).textTheme.labelLarge,
        ),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            children: [
              for (final (i, word) in words.indexed) ...[
                TextSpan(
                  text: widget.arabic.substring(
                    i == 0 ? 0 : words[i - 1].end,
                    word.start,
                  ),
                ),
                if (i < visible)
                  TextSpan(text: word.group(0))
                else
                  TextSpan(
                    text: '•••',
                    semanticsLabel: 'Hidden word',
                    style: TextStyle(
                      color: colors.onSurfaceVariant,
                      backgroundColor: colors.surfaceContainerHighest,
                    ),
                  ),
              ],
            ],
          ),
          textDirection: TextDirection.rtl,
          style: widget.style,
        ),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          children: [
            OutlinedButton(
              onPressed: hidden == 0 ? null : () => setState(() => hidden--),
              child: Text(interfaceText(context, "Reveal next")),
            ),
            TextButton(
              onPressed: hidden == 0 ? null : () => setState(() => hidden = 0),
              child: Text(interfaceText(context, "Show all")),
            ),
            TextButton(
              onPressed: hidden == words.length
                  ? null
                  : () => setState(
                      () => hidden = (hidden + (words.length / 3).ceil()).clamp(
                        0,
                        words.length,
                      ),
                    ),
              child: Text(interfaceText(context, "Hide more")),
            ),
          ],
        ),
      ],
    );
  }
}

class ReadingCounter extends StatelessWidget {
  const ReadingCounter({
    super.key,
    required this.count,
    required this.target,
    required this.increment,
    required this.undo,
    this.part,
  });
  final int count, target;
  final String? part;
  final VoidCallback increment, undo;
  @override
  Widget build(BuildContext context) {
    final done = count >= target;
    final label = done ? 'Complete · $count/$target' : 'Count · $count/$target';
    return Row(
      children: [
        Expanded(
          child: FilledButton(
            onPressed: done ? null : increment,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              minimumSize: const Size(0, 52),
            ),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                if (MediaQuery.textScalerOf(context).scale(14) < 22)
                  SizedBox.square(
                    dimension: 26,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(
                          value: count / target,
                          strokeWidth: 2.5,
                          color: Theme.of(context).colorScheme.onPrimary,
                          backgroundColor: Theme.of(
                            context,
                          ).colorScheme.onPrimary.withValues(alpha: .32),
                        ),
                        Icon(
                          done ? Icons.check : Icons.touch_app_outlined,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                if (part != null) Text(part!),
                Text(label, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        IconButton(
          tooltip: interfaceText(context, "Undo count"),
          onPressed: count == 0 ? null : undo,
          icon: const Icon(Icons.undo),
        ),
      ],
    );
  }
}
