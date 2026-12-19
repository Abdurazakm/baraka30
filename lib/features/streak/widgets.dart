import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../services/app_errors.dart';
import '../../services/app_language.dart';
import '../../services/baraka_calendar.dart';
import '../../services/interface_text.dart';
import '../../widgets/recovery.dart';
import 'choose.dart';
import 'records.dart';
import 'screen.dart';
import 'store.dart';
import 'summary.dart';

String streakDays(BuildContext context, int count) => count == 1
    ? interfaceText(context, '1 day')
    : interfaceText(context, '{v0} days', [count]);

/// Symbols and labels carry the meaning. Color only supports them.
IconData streakIcon(StreakState state) => switch (state) {
  StreakState.active => Icons.check_rounded,
  StreakState.protected => Icons.shield_outlined,
  StreakState.missed => Icons.remove_rounded,
  StreakState.pending => Icons.more_horiz_rounded,
  StreakState.none => Icons.horizontal_rule_rounded,
};

(Color?, Color) streakColors(ColorScheme colors, StreakState state) =>
    switch (state) {
      StreakState.active => (colors.primary, colors.onPrimary),
      StreakState.protected => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
      _ => (null, colors.onSurfaceVariant),
    };

class StreakMark extends StatelessWidget {
  const StreakMark(this.state, {super.key, this.size = 32});
  final StreakState state;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (fill, ink) = streakColors(colors, state);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: state == StreakState.none
            ? null
            : Border.all(
                color: fill ?? colors.outlineVariant,
                width: state == StreakState.pending ? 2 : 1,
              ),
      ),
      child: state == StreakState.none
          ? null
          : Icon(streakIcon(state), size: size * .6, color: ink),
    );
  }
}

/// An eight-pointed star, drawn locally. No pictures or figures.
class StreakStar extends StatelessWidget {
  const StreakStar({
    super.key,
    required this.child,
    this.size = 56,
    this.filled = true,
  });
  final Widget child;
  final double size;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _Star(
          filled ? colors.primary : colors.surfaceContainerHighest,
          filled ? colors.tertiary : colors.outlineVariant,
        ),
        child: Padding(
          padding: EdgeInsets.all(size * .24),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: DefaultTextStyle.merge(
              style: TextStyle(
                color: filled ? colors.onPrimary : colors.onSurfaceVariant,
                fontWeight: FontWeight.w800,
              ),
              child: IconTheme.merge(
                data: IconThemeData(
                  color: filled ? colors.onPrimary : colors.onSurfaceVariant,
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Star extends CustomPainter {
  const _Star(this.fill, this.edge);
  final Color fill, edge;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final outer = size.shortestSide / 2 - 1;
    // Two overlapping squares meet at this radius.
    final inner = outer * cos(pi / 4) / cos(pi / 8);
    final path = Path();
    for (int i = 0; i < 16; i++) {
      final radius = i.isEven ? outer : inner;
      final angle = i * pi / 8 - pi / 2;
      final point = center + Offset(cos(angle), sin(angle)) * radius;
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 1.5
        ..color = edge,
    );
  }

  @override
  bool shouldRepaint(_Star old) => old.fill != fill || old.edge != edge;
}

String streakStatus(BuildContext context, StreakSummary s) {
  if (s.complete) {
    return interfaceText(context, "Today's activity is complete.");
  }
  if (s.current > 0) {
    return interfaceText(
      context,
      'Complete any activity before midnight to continue.',
    );
  }
  if (s.previous == 1) {
    return interfaceText(
      context,
      "Every day is a new beginning. Your previous streak was 1 day. Let's begin again today.",
    );
  }
  if (s.previous > 1) {
    return interfaceText(
      context,
      "Every day is a new beginning. Your previous streak was {v0} days. Let's begin again today.",
      [s.previous],
    );
  }
  return interfaceText(context, 'Complete any one activity to begin.');
}

/// The last seven local dates, ending today.
class StreakWeek extends StatelessWidget {
  const StreakWeek(this.summary, this.prefs, {super.key});
  final StreakSummary summary;
  final SharedPreferences prefs;

  @override
  Widget build(BuildContext context) {
    final text = CalendarText(
      AppStrings.of(context).language,
      hijriShift(prefs),
    );
    final theme = Theme.of(context);
    final week = Row(
      children: [
        for (int back = 6; back >= 0; back--)
          Expanded(
            child: Builder(
              builder: (context) {
                final date = streakDayAfter(summary.today, -back);
                final civil = DateTime.parse(date);
                final state = summary.on(date);
                return Semantics(
                  label:
                      '${text.full.format(civil)}, ${interfaceText(context, state.label)}',
                  excludeSemantics: true,
                  child: Column(
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          text.weekdays[civil.weekday % 7],
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: back == 0 ? FontWeight.w800 : null,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      StreakMark(state, size: 30),
                    ],
                  ),
                );
              },
            ),
          ),
      ],
    );
    return Semantics(container: true, child: week);
  }
}

class StreakCard extends StatelessWidget {
  const StreakCard(this.prefs, {super.key, this.openTab});
  final SharedPreferences prefs;
  final ValueChanged<int>? openTab;

  @override
  Widget build(BuildContext context) {
    final store = StreakStore(prefs);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final summary = store.readable;
        if (summary == null) {
          return Card(
            margin: const EdgeInsets.only(top: 10),
            child: ListTile(
              leading: const Icon(Icons.error_outline),
              title: Text(interfaceText(context, 'Daily Baraka Streak')),
              subtitle: Text(
                interfaceText(
                  context,
                  'Your saved activity could not be read. It has not been changed.',
                ),
              ),
              onTap: () => openStreak(context, openTab: openTab),
            ),
          );
        }
        if (store.hidden || !store.tracking) return const SizedBox.shrink();
        final theme = Theme.of(context);
        final still = MediaQuery.disableAnimationsOf(context);
        void open() => openStreak(context, openTab: openTab);
        return Card(
          margin: const EdgeInsets.only(top: 10),
          clipBehavior: Clip.antiAlias,
          // A screen reader stops at the summary, the week and the button.
          semanticContainer: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  container: true,
                  button: true,
                  child: InkWell(
                    onTap: open,
                    child: Row(
                      children: [
                        AnimatedSwitcher(
                          duration: Duration(milliseconds: still ? 0 : 450),
                          child: StreakStar(
                            key: ValueKey((summary.complete, summary.current)),
                            size: 60,
                            filled: summary.complete,
                            child: Text('${summary.current}'),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                interfaceText(context, 'Daily Baraka Streak'),
                                style: theme.textTheme.titleMedium,
                              ),
                              if (summary.current > 0)
                                Text(
                                  interfaceText(
                                    context,
                                    'Current streak: {v0}',
                                    [streakDays(context, summary.current)],
                                  ),
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              const SizedBox(height: 2),
                              Text(
                                streakStatus(context, summary),
                                style: theme.textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          semanticLabel: interfaceText(
                            context,
                            'Streak history',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                // Screen readers open the history from the summary above.
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  excludeFromSemantics: true,
                  onTap: open,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 14, bottom: 4),
                    child: StreakWeek(summary, prefs),
                  ),
                ),
                if (store.failed)
                  TextButton.icon(
                    icon: const Icon(Icons.refresh),
                    onPressed: () => store.refresh().catchError((Object _) {
                      if (context.mounted) {
                        showProblem(context, AppProblem.storage);
                      }
                    }),
                    label: Text(
                      interfaceText(
                        context,
                        "Today's activity could not be saved. Retry.",
                      ),
                    ),
                  ),
                TextButton.icon(
                  onPressed: () =>
                      chooseStreakActivity(context, prefs, openTab: openTab),
                  icon: const Icon(Icons.add_task_rounded),
                  label: Text(interfaceText(context, 'Choose an activity')),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// An explicit end to a passage for readers that had no completion signal.
class FinishReading extends StatefulWidget {
  const FinishReading({
    super.key,
    required this.prefs,
    required this.activity,
    required this.reference,
  });
  final SharedPreferences prefs;
  final StreakActivity activity;
  final String reference;

  @override
  State<FinishReading> createState() => _FinishReadingState();
}

class _FinishReadingState extends State<FinishReading> {
  bool busy = false;

  Future<void> _save(Future<void> Function() change) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await change();
    } catch (_) {
      if (mounted) showProblem(context, AppProblem.storage);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = StreakStore(widget.prefs);
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final bool done;
        try {
          if (!store.tracking) return const SizedBox.shrink();
          done = store.finished(widget.activity, widget.reference);
        } on Exception {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: done
              ? Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  children: [
                    Icon(
                      Icons.check_circle_outline,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    Text(interfaceText(context, 'Finished today')),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () => _save(
                              () =>
                                  store.undo(widget.activity, widget.reference),
                            ),
                      child: Text(interfaceText(context, 'Undo')),
                    ),
                  ],
                )
              : Center(
                  child: FilledButton.tonalIcon(
                    icon: const Icon(Icons.done_rounded),
                    onPressed: busy
                        ? null
                        : () => _save(
                            () => store.complete(
                              widget.activity,
                              widget.reference,
                            ),
                          ),
                    label: Text(interfaceText(context, 'Finish reading')),
                  ),
                ),
        );
      },
    );
  }
}

/// A short message after the first completion of the day.
String streakMessage(AppLanguage language, StreakMoment moment) => [
  language.localize(
    "MashaAllah! Today's activity is complete. May Allah accept your good deeds.",
  ),
  if (streakMilestones[moment.badge] case final badge?)
    '${language.localize('New badge')} · ${language.localize(badge)}',
].join('\n');

Future<void> openStreak(BuildContext context, {ValueChanged<int>? openTab}) =>
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => StreakScreen(openTab: openTab)),
    );
