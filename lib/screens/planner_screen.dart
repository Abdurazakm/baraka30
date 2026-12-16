import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import '../features/khatmah/insights.dart';
import '../features/khatmah/dashboard.dart';
import '../features/khatmah/schedule.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../features/khatmah/editor.dart';
import '../features/khatmah/plan.dart';
import '../features/khatmah/reminders.dart';
import '../features/khatmah/store.dart';
import '../services/app_language.dart';
import '../services/baraka_calendar.dart';
import '../services/khatmah.dart';
import '../services/notification_service.dart';
import 'azkar_screen.dart';
import 'more_screen.dart';

import 'prayer_screen.dart';

class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key, this.roundsGoalNotifier});
  final ValueNotifier<int>? roundsGoalNotifier;
  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> with RecoverableLoad {
  KhatmahStore? data;
  Timer? tick;
  bool saving = false;
  String t(String en, String am) => words(context, en, am);
  @override
  void initState() {
    super.initState();
    loadPreferences((p) => data = KhatmahStore(p));
    tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    tick?.cancel();
    super.dispose();
  }

  Future<void> save(
    KhatmahPlan next, {
    bool restart = false,
    bool request = false,
  }) async {
    if (saving) return;
    setState(() => saving = true);
    var permission = request;
    try {
      if (request) {
        await NotificationService.instance.requestAlarmNotificationAccess();
      }
      permission = false;
      final store = data!;
      if (restart || next.first != store.plan.first) {
        await store.prefs.remove('plan.base');
      }
      await store.configure(next, restart: restart);
      widget.roundsGoalNotifier?.value = next.rounds;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              permission
                  ? t(
                      'Allow notifications in Android settings to turn on reminders.',
                      'በስልክ ቅንብሮች ውስጥ ማሳወቂያዎችን ይፍቀዱ።',
                    )
                  : t(
                      'Could not save the plan. Check available storage.',
                      'ዕቅዱ አልተቀመጠም።',
                    ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> edit({bool restart = false}) async {
    final next = await Navigator.push<KhatmahPlan>(
      context,
      MaterialPageRoute(
        builder: (_) => PlanEditor(data!.plan, restart: restart),
      ),
    );
    if (mounted && next != null) await save(next, restart: restart);
  }

  Future<void> evening(KhatmahPlan p) async {
    final m = p.evening ?? 1260;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    if (mounted && time != null) {
      await save(
        p.edit(evening: time.hour * 60 + time.minute),
        request: p.evening == null,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = data;
    final theme = Theme.of(context);
    final color = theme.colorScheme;
    final s = AppStrings.of(context);
    final names = [
      s.prayerFajr(),
      s.prayerDhuhr(),
      s.prayerAsr(),
      s.prayerMaghrib(),
      s.prayerIsha(),
    ];
    final calendar = CalendarText(s.language, hijriShift(store?.prefs));
    return Scaffold(
      appBar: AppBar(title: Text(t('Khatmah planner', 'የኸትማ ዕቅድ'))),
      body: store == null
          ? loadFailure ?? const Center(child: CircularProgressIndicator())
          : SafeArea(
              child: ListenableBuilder(
                listenable: store,
                builder: (context, _) {
                  final p = store.plan;
                  final now = DateTime.now();
                  final day = p.on(now);
                  final times = store.calendar.times(now);
                  final percent = (100 * p.pages.length / p.total).floor();
                  final next = p.next;
                  final streak = store.streak(now);
                  final m = p.evening;
                  final copy = store.copy;
                  final nextAlert = store.nextAlert(now);
                  final unread = p.assignments.take(day.left).toList();
                  Widget block(int i) {
                    final n = day.outstanding(i);
                    final done = n == 0;
                    final behind =
                        times.length == 5 &&
                        now.isAfter(
                          times[i].add(
                            Duration(minutes: store.delays[i] ?? 15),
                          ),
                        );
                    final label = day.quotas[i] == 0
                        ? t('Rest', 'ዕረፍት')
                        : done
                        ? t('Completed', 'ተጠናቋል')
                        : behind
                        ? t('Behind', 'ዘግይቷል')
                        : t('Pending', 'ይቀራል');
                    final range = pageRanges(
                      unread
                          .skip(
                            (day.before(i) - day.done).clamp(0, unread.length),
                          )
                          .take(n),
                      rounds: p.rounds > 1,
                    );
                    return ListTile(
                      leading: Icon(
                        done
                            ? Icons.check_circle_rounded
                            : behind
                            ? Icons.schedule_rounded
                            : Icons.circle_outlined,
                        color: done
                            ? color.primary
                            : behind
                            ? color.tertiary
                            : color.outline,
                      ),
                      title: Text(names[i]),
                      subtitle: Text(
                        [label, if (range.isNotEmpty) range].join(' · '),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Text(
                        '${day.quotas[i] - n} / ${day.quotas[i]}',
                        style: theme.textTheme.titleSmall,
                      ),
                    );
                  }

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                    children: [
                      Card(
                        color: color.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: DefaultTextStyle.merge(
                            style: TextStyle(color: color.onPrimaryContainer),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  store.paused
                                      ? t('Plan paused', 'ዕቅድ ቆሟል')
                                      : next == null
                                      ? p.first == 1
                                            ? t('Khatmah complete', 'ኸትማ ተጠናቋል')
                                            : t(
                                                'Reading plan complete',
                                                'የንባብ ዕቅዱ ተጠናቋል',
                                              )
                                      : s.todaysProgress(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  t(
                                    interfaceText(
                                      context,
                                      "{v0} / {v1} pages today",
                                      [day.done, day.target],
                                    ),
                                    'ዛሬ ${day.done} / ${day.target} ገጾች',
                                  ),
                                  style: theme.textTheme.headlineSmall
                                      ?.copyWith(
                                        color: color.onPrimaryContainer,
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                                const SizedBox(height: 12),
                                LinearProgressIndicator(
                                  value: day.progress,
                                  minHeight: 10,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  t(
                                    day.scheduled == 0
                                        ? interfaceText(
                                            context,
                                            "No pages scheduled · {v0} day streak",
                                            [streak],
                                          )
                                        : interfaceText(
                                            context,
                                            "{v0} of {v1} Salah blocks complete · {v2} day streak",
                                            [
                                              day.completed,
                                              day.scheduled,
                                              streak,
                                            ],
                                          ),
                                    '${day.completed} / ${day.scheduled} ተጠናቋል · $streak ተከታታይ ቀናት',
                                  ),
                                ),
                                const SizedBox(height: 18),
                                Text(
                                  t(
                                    p.first == 1
                                        ? interfaceText(
                                            context,
                                            "{v0}× Khatmah · {v1} days · {v2}",
                                            [
                                              p.rounds,
                                              p.days,
                                              calendar.dual(p.deadline),
                                            ],
                                          )
                                        : interfaceText(
                                            context,
                                            "From page {v0} · {v1} days · {v2}",
                                            [
                                              p.first,
                                              p.days,
                                              calendar.dual(p.deadline),
                                            ],
                                          ),
                                    '${p.rounds} ዙር · ${p.days} ቀናት · ${calendar.dual(p.deadline)}',
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${p.pages.length} / ${p.total} ${s.pagesLabel()} · $percent%',
                                ),
                                const SizedBox(height: 6),
                                LinearProgressIndicator(
                                  value: p.pages.length / p.total,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                const SizedBox(height: 16),
                                if (store.paused)
                                  FilledButton(
                                    onPressed: () =>
                                        Khatmah(store.prefs).pause(false),
                                    child: Text(t('Resume plan', 'ዕቅድ ቀጥል')),
                                  )
                                else if (next != null)
                                  FilledButton.icon(
                                    icon: const Icon(Icons.menu_book_rounded),
                                    onPressed: () =>
                                        resumeReading(context, store),
                                    label: Text(
                                      t(
                                        interfaceText(
                                          context,
                                          "Read from page {v0}",
                                          [KhatmahPlan.number(p.resumeId)],
                                        ),
                                        'ከገጽ ${KhatmahPlan.number(p.resumeId)} ጀምር',
                                      ),
                                    ),
                                  ),
                                if (day.daysLeft <= 0 && next != null)
                                  Text(
                                    t(
                                      'Your end date has passed. Extend the duration or finish at your pace.',
                                      'የማጠናቀቂያ ቀኑ አልፏል። ጊዜውን ማራዘም ይችላሉ።',
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Wrap(
                        alignment: WrapAlignment.spaceEvenly,
                        children: [
                          TextButton.icon(
                            onPressed: saving ? null : () => edit(),
                            icon: const Icon(Icons.tune),
                            label: Text(t('Edit plan', 'ዕቅድ አስተካክል')),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const ReadingPlan(),
                                ),
                              );
                              if (mounted) setState(() {});
                            },
                            icon: const Icon(Icons.calendar_month_outlined),
                            label: Text(t('Schedule', 'መርሐ ግብር')),
                          ),
                        ],
                      ),
                      PlanActions(store, newPlan: () => edit(restart: true)),
                      Text(
                        s.dailyReadingSchedule(),
                        style: theme.textTheme.titleMedium,
                      ),
                      Card(
                        child: Column(
                          children: [for (int i = 0; i < 5; i++) block(i)],
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (civil(now).difference(p.opened ?? p.start).inDays >=
                          7)
                        Card(
                          child: ListTile(
                            leading: const Icon(Icons.date_range_outlined),
                            title: Text(copy('Weekly review')),
                            subtitle: Text(
                              [
                                ReadingWeek(p, now).summary(copy),
                                if (day.left > 0 && !store.paused)
                                  copy.fill(
                                    'Try # pages in 10 minutes',
                                    Insights(
                                      p,
                                      store.archives,
                                      now,
                                      minimum: store.minimumSeconds,
                                    ).suggested(10).clamp(1, day.left),
                                  ),
                              ].join('\n'),
                            ),
                          ),
                        ),
                      Text(
                        t('Reading reminders', 'የንባብ ማሳሰቢያዎች'),
                        style: theme.textTheme.titleMedium,
                      ),
                      Card(
                        child: Column(
                          children: [
                            SwitchListTile(
                              value: p.afterPrayer,
                              title: Text(t('After Salah', 'ከሰላት በኋላ')),
                              subtitle: Text(
                                p.afterPrayer &&
                                        store.delays.any((d) => d != 15)
                                    ? t('Custom times in Reminders', 'ብጁ ሰዓቶች')
                                    : t(
                                        '15 minutes after each prayer, if pages remain',
                                        'ገጾች ከቀሩ ከሰላት 15 ደቂቃ በኋላ',
                                      ),
                              ),
                              onChanged:
                                  saving || (times.isEmpty && !p.afterPrayer)
                                  ? null
                                  : (v) => save(
                                      p.edit(afterPrayer: v),
                                      request: v,
                                    ),
                            ),
                            if (times.isEmpty)
                              ListTile(
                                leading: const Icon(
                                  Icons.location_city_outlined,
                                ),
                                title: Text(
                                  t('Choose a prayer location', 'የሰላት ቦታ ይምረጡ'),
                                ),
                                onTap: () async {
                                  await Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          const PrayerScreen(active: true),
                                    ),
                                  );
                                  if (mounted) await store.refresh();
                                },
                              ),
                            SwitchListTile(
                              value: m != null,
                              title: Text(t('Evening check-in', 'የማታ ማሳሰቢያ')),
                              subtitle: Text(
                                t(
                                  'Only when today’s goal is unfinished',
                                  'የዛሬ ግብ ካልተጠናቀቀ ብቻ',
                                ),
                              ),
                              onChanged: saving
                                  ? null
                                  : (v) => v
                                        ? evening(p)
                                        : save(p.edit(clearEvening: true)),
                            ),
                            if (m != null)
                              ListTile(
                                leading: const Icon(Icons.schedule),
                                title: Text(
                                  TimeOfDay(
                                    hour: m ~/ 60,
                                    minute: m % 60,
                                  ).format(context),
                                ),
                                trailing: const Icon(Icons.edit_outlined),
                                onTap: saving ? null : () => evening(p),
                              ),
                            ListTile(
                              leading: const Icon(Icons.bedtime_outlined),
                              title: Text(copy('Daily routines')),
                              subtitle: Text(
                                '${copy(store.preferences.style)} · ${copy("Quiet hours")} · ${copy("Weekly review")}',
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () =>
                                  openJourneyTool(context, AlertOptions(store)),
                            ),
                            if (nextAlert != null)
                              ListTile(
                                leading: const Icon(
                                  Icons.notifications_active_outlined,
                                ),
                                title: Text(
                                  '${copy("Next reminder")} · ${calendar.dual(nextAlert.at)} · ${TimeOfDay.fromDateTime(nextAlert.at).format(context)}',
                                ),
                                subtitle: Text(
                                  '${nextAlert.title}\n${nextAlert.body}',
                                ),
                              ),
                            if (store.remindersUnavailable)
                              ListTile(
                                title: Text(
                                  t(
                                    'Check Android notification settings and retry',
                                    'የማሳወቂያ ቅንብር ይመልከቱ',
                                  ),
                                ),
                                onTap: () => save(p, request: true),
                              ),
                          ],
                        ),
                      ),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t(
                                  'Minimum reading time per page',
                                  'የአንድ ገጽ ዝቅተኛ የንባብ ጊዜ',
                                ),
                                style: theme.textTheme.titleMedium,
                              ),
                              DropdownButton<int>(
                                key: const ValueKey('minimum-reading-seconds'),
                                value: store.selectedSeconds,
                                isExpanded: true,
                                items: [
                                  for (final seconds
                                      in KhatmahStore.readingTimes)
                                    DropdownMenuItem(
                                      value: seconds,
                                      child: Text(
                                        t(
                                          interfaceText(
                                            context,
                                            "{v0} seconds",
                                            [seconds],
                                          ),
                                          '$seconds ሰከንድ',
                                        ),
                                      ),
                                    ),
                                ],
                                onChanged: (seconds) async {
                                  if (seconds == null) return;
                                  try {
                                    await store.setMinimumSeconds(seconds);
                                  } catch (_) {
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            t(
                                              'Could not save reading time.',
                                              'የንባብ ጊዜ አልተቀመጠም።',
                                            ),
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                              ),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                value: store.adaptive,
                                title: Text(copy('Learn my reading pace')),
                                subtitle: Text(
                                  t(
                                    interfaceText(
                                      context,
                                      "After 5 timed pages across 3 days, use half your usual pace, within {v0}–120 seconds. Current minimum {v1}s.",
                                      [
                                        store.selectedSeconds,
                                        store.minimumSeconds,
                                      ],
                                    ),
                                    'በ3 ቀናት 5 ገጾችን ካነበቡ በኋላ የንባብ ጊዜዎን ግማሽ ይጠቀማል። አሁን ${store.minimumSeconds} ሰከንድ።',
                                  ),
                                ),
                                onChanged: (v) => store.verification(learn: v),
                              ),
                              SwitchListTile(
                                contentPadding: EdgeInsets.zero,
                                value: store.confirm,
                                title: Text(copy('Confirm after the timer')),
                                onChanged: (v) =>
                                    store.verification(requireTap: v),
                              ),
                              Text(
                                t(
                                  'Keep the same page open for the full time. Turning a page or leaving the reader restarts the timer. Use the reader menu to correct a page or log reading from a printed Mushaf.',
                                  'ገጹን ለተመረጠው ጊዜ ክፍት ያድርጉ። ገጽ ሲቀይሩ ወይም ሲወጡ ሰዓቱ እንደገና ይጀምራል። ከመጽሐፍ ያነበቡትን በንባብ ምናሌ ይመዝግቡ።',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t('Last 14 days', 'ያለፉት 14 ቀናት'),
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 12),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  for (int k = 13; k >= 0; k--)
                                    Expanded(
                                      child: Builder(
                                        builder: (context) {
                                          final date = DateTime(
                                            now.year,
                                            now.month,
                                            now.day - k,
                                          );
                                          final value = p.log[dayId(date)] ?? 0;
                                          final peak = p.log.values.fold<int>(
                                            1,
                                            (a, b) => a > b ? a : b,
                                          );
                                          return Tooltip(
                                            message:
                                                '${dayId(date)} · $value ${s.pagesLabel()}',
                                            child: Column(
                                              children: [
                                                FittedBox(
                                                  child: Text(
                                                    '$value',
                                                    style: theme
                                                        .textTheme
                                                        .labelSmall,
                                                  ),
                                                ),
                                                AnimatedContainer(
                                                  duration: const Duration(
                                                    milliseconds: 220,
                                                  ),
                                                  margin:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 2,
                                                      ),
                                                  height: 4 + value / peak * 74,
                                                  decoration: BoxDecoration(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                    color: value == 0
                                                        ? color.outlineVariant
                                                        : color.primary,
                                                  ),
                                                ),
                                                FittedBox(
                                                  child: Text(
                                                    '${date.day}',
                                                    style: theme
                                                        .textTheme
                                                        .labelSmall,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      ExpansionTile(
                        title: Text(t('Reading history', 'የንባብ ታሪክ')),
                        children: [
                          for (final d
                              in (p.log.keys.toList()..sort()).reversed)
                            ListTile(
                              title: Text(d),
                              trailing: Text('${p.log[d]} ${s.pagesLabel()}'),
                            ),
                          for (final old in store.archives.reversed)
                            ListTile(
                              leading: const Icon(Icons.archive_outlined),
                              title: Text(dayId(old.start)),
                              subtitle: Text(
                                '${old.pages.length} / ${old.total} ${s.pagesLabel()}',
                              ),
                            ),
                        ],
                      ),
                      if (next != null)
                        TextButton(
                          onPressed: saving ? null : () => edit(restart: true),
                          child: Text(t('New plan', 'አዲስ ዕቅድ')),
                        ),
                    ],
                  );
                },
              ),
            ),
    );
  }
}
