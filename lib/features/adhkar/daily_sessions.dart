import 'package:baraka30/services/interface_text.dart';
import 'dart:async';
import 'package:flutter/material.dart';

import '../../services/daily_checklist.dart';
import '../../services/notification_service.dart';
import 'data/library.dart';
import 'visuals.dart';

class DailySessions extends StatefulWidget {
  const DailySessions({
    super.key,
    required this.store,
    required this.sessions,
    required this.open,
    this.bedtime,
  });
  final ReadingStore store;
  final List<AdhkarCategory> sessions;
  final AdhkarCategory? bedtime;
  final ValueChanged<AdhkarCategory> open;
  @override
  State<DailySessions> createState() => _DailySessionsState();
}

class _DailySessionsState extends State<DailySessions>
    with WidgetsBindingObserver {
  Timer? timer;
  final reminders = NotificationService.instance;
  bool saving = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    schedule();
  }

  void schedule() {
    final now = DateTime.now();
    timer?.cancel();
    timer = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      () {
        if (mounted) {
          setState(() {});
          schedule();
        }
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      setState(() {});
      schedule();
    }
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  TimeOfDay? time(int i) => reminders.parseTime(
    widget.store.prefs.getString(NotificationService.keys[i + 2]),
  );
  Future<void> edit(int i) async {
    if (saving) return;
    final existing = time(i);
    final title = interfaceText(context, widget.sessions[i].title);
    final reminderTitle = interfaceText(
      context,
      i == 0 ? 'Morning Azkar' : 'Evening Azkar',
    );
    final done = DailyChecklist.sessionDone(
      widget.store.prefs,
      widget.store.day(DateTime.now()),
      i,
    );
    final option = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                interfaceText(context, "{v0} reminder", [title]),
                style: Theme.of(ctx).textTheme.headlineSmall,
              ),
              const SizedBox(height: 10),
              Text(
                done
                    ? interfaceText(
                        context,
                        "Already complete today. Today’s reminder is skipped.",
                      )
                    : interfaceText(
                        context,
                        "Only remind me if this session is unfinished. Completing a personal routine also counts.",
                      ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                icon: const Icon(Icons.schedule),
                label: Text(
                  existing == null
                      ? interfaceText(context, "Choose time")
                      : interfaceText(context, "Change time · {v0}", [
                          existing.format(ctx),
                        ]),
                ),
                onPressed: () => Navigator.pop(ctx, 'set'),
              ),
              if (existing != null)
                TextButton(
                  onPressed: () => Navigator.pop(ctx, 'off'),
                  child: Text(interfaceText(context, "Turn off")),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || option == null) return;
    TimeOfDay? value;
    if (option == 'set') {
      value = await showTimePicker(
        context: context,
        initialTime: existing ?? TimeOfDay.now(),
      );
      if (value == null || !mounted) return;
    }
    setState(() => saving = true);
    try {
      await reminders.initialize();
      await reminders.change(i + 2, value, reminderTitle);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              value == null
                  ? interfaceText(context, "Reminder off")
                  : interfaceText(context, "{v0} reminder saved", [title]),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              interfaceText(
                context,
                "Could not update the reminder. Check notification permissions.",
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Widget card(int i) {
    final theme = Theme.of(context);
    final c = widget.sessions[i];
    final now = DateTime.now();
    final total = c.entries.length;
    final done = widget.store.completed(c, now);
    final minutes = widget.store.remainingMinutes(c, now);
    final alert = time(i);
    final color = i == 0
        ? theme.colorScheme.tertiary
        : theme.colorScheme.primary;
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => widget.open(c),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(height: 78, child: AdhkarScene(c)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        interfaceText(context, c.title),
                        style: theme.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      LinearProgressIndicator(
                        value: done / total,
                        color: color,
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(6),
                        semanticsLabel: interfaceText(context, c.title),
                        semanticsValue: '$done of $total',
                      ),
                      const SizedBox(height: 7),
                      Text(
                        interfaceText(context, "{v0} / {v1} today", [
                          done,
                          total,
                        ]),
                        style: theme.textTheme.labelLarge,
                      ),
                      Tooltip(
                        message: interfaceText(
                          context,
                          'Estimates use 90 Arabic words per minute including remaining repetitions.',
                        ),
                        child: Text(
                          done == total
                              ? interfaceText(context, "Complete")
                              : interfaceText(
                                  context,
                                  "{v0} left · ~{v1} min",
                                  [total - done, minutes],
                                ),
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: saving ? null : () => edit(i),
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 48),
              padding: const EdgeInsets.symmetric(horizontal: 6),
            ),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 5,
              children: [
                Icon(
                  alert == null
                      ? Icons.notifications_none
                      : Icons.notifications_active_outlined,
                  size: 18,
                ),
                Text(
                  alert?.format(context) ?? interfaceText(context, 'Remind me'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stacked =
        MediaQuery.textScalerOf(context).scale(16) > 21 ||
        MediaQuery.sizeOf(context).width < 350;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stacked) ...[
            card(0),
            const SizedBox(height: 10),
            card(1),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: card(0)),
                const SizedBox(width: 12),
                Expanded(child: card(1)),
              ],
            ),
          if (widget.bedtime case final bedtime?) ...[
            const SizedBox(height: 12),
            _BedtimeCard(
              chapter: bedtime,
              resume: widget.store.resume(bedtime, DateTime.now()),
              open: () => widget.open(bedtime),
            ),
          ],
        ],
      ),
    );
  }
}

class _BedtimeCard extends StatelessWidget {
  const _BedtimeCard({
    required this.chapter,
    required this.resume,
    required this.open,
  });
  final AdhkarCategory chapter;
  final int resume;
  final VoidCallback open;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final readings = interfaceText(context, '{v0} readings', [
      chapter.entries.length,
    ]);
    return Material(
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      color: const Color(0xff282a5e),
      child: Ink(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xff282a5e), Color(0xff514884)],
          ),
        ),
        child: InkWell(
          onTap: open,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(10, 12, 16, 12),
            child: Row(
              children: [
                const SizedBox(
                  width: 74,
                  height: 58,
                  child: CustomPaint(painter: _Moon()),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        interfaceText(context, chapter.title),
                        style: text.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        resume == 0
                            ? readings
                            : interfaceText(context, "{v0} · Resume at {v1}", [
                                readings,
                                resume + 1,
                              ]),
                        style: text.bodyMedium?.copyWith(
                          color: const Color(0xffe4e1ff),
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Moon extends CustomPainter {
  const _Moon();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0x19ffdd97);
    const center = Offset(36, 29);
    canvas.drawCircle(center, 27, paint);
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: center, radius: 20)),
        Path()
          ..addOval(Rect.fromCircle(center: const Offset(45, 22), radius: 18)),
      ),
      paint..color = const Color(0xffffdd93),
    );
    for (final (x, y, r) in const [
      (49.0, 17.0, 5.0),
      (63.0, 35.0, 3.5),
      (10.0, 12.0, 3.0),
      (30.0, 54.0, 2.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(x, y - r)
          ..lineTo(x + r * .32, y - r * .32)
          ..lineTo(x + r, y)
          ..lineTo(x + r * .32, y + r * .32)
          ..lineTo(x, y + r)
          ..lineTo(x - r * .32, y + r * .32)
          ..lineTo(x - r, y)
          ..lineTo(x - r * .32, y - r * .32)
          ..close(),
        paint..color = const Color(0xfffff4dc),
      );
    }
  }

  @override
  bool shouldRepaint(_Moon oldDelegate) => false;
}
