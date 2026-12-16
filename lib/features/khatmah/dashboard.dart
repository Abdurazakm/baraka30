import 'package:baraka30/services/interface_text.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../screens/quran_screen.dart';
import '../../screens/azkar_screen.dart';
import '../../services/khatmah.dart';
import '../../services/app_language.dart';
import '../../services/baraka_calendar.dart';
import 'insights.dart';
import 'journey.dart';
import 'plan.dart';
import 'reminders.dart';
import 'rhythm.dart';
import 'schedule.dart';
import 'store.dart';
import 'text_reader.dart';

void openJourneyTool(BuildContext context, Widget tool) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => tool));
}

void resumeReading(BuildContext context, KhatmahStore store) {
  final plan = store.plan;
  final page = KhatmahPlan.number(plan.resumeId);
  if ((store.prefs.getString('reader.layout') ?? 'madani') != 'madani') {
    openJourneyTool(context, TextReader(store, page));
  } else {
    openJourneyTool(context, QuranScreen(planPage: page));
  }
}

class NextAssignment extends StatelessWidget {
  const NextAssignment(this.store, {super.key, this.home = false});
  final KhatmahStore store;
  final bool home;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      String t(String a, String b) => words(context, a, b);
      final theme = Theme.of(context), scheme = theme.colorScheme;
      final now = DateTime.now();
      final calendar = CalendarText(
        AppStrings.of(context).language,
        hijriShift(store.prefs),
      );
      final p = store.plan;
      final day = p.on(now);
      final info = Insights(
        p,
        store.archives,
        now,
        minimum: store.minimumSeconds,
      );
      final index = List.generate(
        5,
        (i) => i,
      ).where((i) => day.outstanding(i) > 0).firstOrNull;
      final remaining = index == null ? 0 : day.outstanding(index);
      final complete = p.remaining == 0;
      final gap = p.behind(now);
      final page = KhatmahPlan.number(p.resumeId);
      final partial = p.partial[p.resumeId];
      final range = pageRanges(
        [
          if (remaining > 0) p.resumeId,
          ...p.unread
              .where((n) => n != p.resumeId)
              .take(max(0, min(remaining - 1, 12))),
        ],
        rounds: p.rounds > 1,
        roundLabel: calendar.language == AppLanguage.english
            ? null
            : '${interfaceText(context, 'Khatmah')} ',
      );
      final estimated = interfaceDuration(context, info.pace * remaining);
      final missed =
          day.done == 0 &&
          p.log.isNotEmpty &&
          !p.log.containsKey(
            dayId(civil(now).subtract(const Duration(days: 1))),
          );
      final text = store.paused
          ? t('Plan paused', 'ዕቅዱ ቆሟል')
          : complete
          ? t('Plan complete', 'ዕቅዱ ተጠናቋል')
          : index == null
          ? day.target == 0
                ? t('Rest day', 'የእረፍት ቀን')
                : t('Today’s goal reached', 'የዛሬ ግብ ተጠናቋል')
          : [
              calendar.language.prayerNames[index],
              remaining == 1
                  ? interfaceText(context, '1 page')
                  : interfaceText(context, '{v0} pages', [remaining]),
              '~$estimated',
            ].join(' · ');
      return Card(
        clipBehavior: Clip.antiAlias,
        color: home ? scheme.primaryContainer : scheme.surfaceContainerLow,
        child: InkWell(
          onTap: home ? () => Navigator.pushNamed(context, '/planner') : null,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (home) ...[
                  Row(
                    children: [
                      Icon(Icons.auto_stories_rounded, color: scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          t('Khatmah planner', 'የኸትማ ዕቅድ'),
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    t(
                      interfaceText(context, "{v0} / {v1} pages today", [
                        day.done,
                        day.target,
                      ]),
                      'ዛሬ ${day.done} / ${day.target} ገጾች',
                    ),
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 10),
                  LinearProgressIndicator(
                    value: day.progress,
                    minHeight: 9,
                    borderRadius: BorderRadius.circular(16),
                    semanticsLabel: interfaceText(
                      context,
                      'Daily reading progress',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t(
                      interfaceText(
                        context,
                        "Day {v0} of {v1} · {v2} · {v3} day streak",
                        [
                          (p.days - day.daysLeft + 1).clamp(1, p.days),
                          p.days,
                          day.scheduled == 0
                              ? interfaceText(context, 'Rest')
                              : interfaceText(context, '{v0}/{v1} blocks', [
                                  day.completed,
                                  day.scheduled,
                                ]),
                          store.streak(now),
                        ],
                      ),
                      'ቀን ${p.days - day.daysLeft + 1} · ${day.completed}/${day.scheduled} · ${store.streak(now)} ቀናት',
                    ),
                  ),
                  const Divider(height: 22),
                ],
                if (missed && !complete && !store.paused)
                  Text(
                    t(
                      'Welcome back. Pick up where you left off.',
                      'እንኳን ደህና መጡ። ካቆሙበት ይቀጥሉ።',
                    ),
                  ),
                Text(
                  text,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (!store.paused && !complete) ...[
                  if (range.isNotEmpty)
                    Text(
                      t(
                        interfaceText(context, "Pages {v0}{v1}", [
                          range,
                          remaining > 13 ? "…" : "",
                        ]),
                        'ገጾች $range',
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  if (partial != null)
                    Text(
                      interfaceText(context, "Resume at Ayah {v0}", [partial]),
                    ),
                  if (index != null)
                    Text(
                      gap > 0
                          ? interfaceText(
                              context,
                              "{v0} pages carried over · targets adjusted.",
                              [gap],
                            )
                          : day.daysLeft <= 0
                          ? interfaceText(
                              context,
                              'End date reached · adjust your pace',
                            )
                          : interfaceText(context, 'On track for {v0}', [
                              calendar.dual(p.deadline),
                            ]),
                    ),
                  if (home)
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton.icon(
                          icon: const Icon(Icons.menu_book_outlined),
                          onPressed: () => resumeReading(context, store),
                          label: Text(
                            t(
                              interfaceText(context, "Read from page {v0}", [
                                page,
                              ]),
                              'ከገጽ $page ጀምር',
                            ),
                          ),
                        ),
                        if (gap > 0)
                          TextButton(
                            onPressed: () =>
                                openJourneyTool(context, RecoveryScreen(store)),
                            child: Text(interfaceText(context, "Adjust pace")),
                          ),
                      ],
                    ),
                ],
                if (!home &&
                    info.prediction != null &&
                    !complete &&
                    !store.paused)
                  Text(
                    interfaceText(context, "At your recent pace · {v0}", [
                      calendar.dual(info.prediction!),
                    ]),
                  ),
                if (!home && !complete && !store.paused) _MoveBlock(store, now),
                if (home && complete)
                  Text(
                    interfaceText(
                      context,
                      "View your journey and choose your next plan",
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _MoveBlock extends StatelessWidget {
  const _MoveBlock(this.store, this.now);
  final KhatmahStore store;
  final DateTime now;
  @override
  Widget build(BuildContext context) {
    final times = store.calendar.times(now);
    final i = times.indexWhere((t) => t.isAfter(now));
    final p = store.plan, d = p.on(now);
    if (i < 1 || d.before(i) <= d.done || d.left == 0) {
      return const SizedBox.shrink();
    }
    return TextButton(
      onPressed: () async {
        final moved = p.moveMissed(now, i);
        final approve = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: Text(interfaceText(context, "Move remaining pages?")),
            content: Text(
              interfaceText(
                context,
                "From {v0} today · {v1} pages. Your deadline stays the same.",
                [
                  interfaceText(context, prayerNames[i]),
                  moved.on(now).quotas.skip(i).join(" / "),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: Text(interfaceText(context, "Keep schedule")),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(interfaceText(context, "Move pages")),
              ),
            ],
          ),
        );
        if (approve == true) await store.configure(moved);
      },
      child: Text(
        interfaceText(context, "Move earlier pages to {v0} and later", [
          interfaceText(context, prayerNames[i]),
        ]),
      ),
    );
  }
}

class PlanActions extends StatelessWidget {
  const PlanActions(this.db, {super.key, required this.newPlan});
  final KhatmahStore db;
  final VoidCallback newPlan;
  @override
  Widget build(BuildContext context) {
    final p = db.plan;
    final profile = p.rhythm.profile;
    final theme = Theme.of(context);
    final done = p.remaining == 0;
    Widget tool(IconData icon, String label, Widget target) =>
        OutlinedButton.icon(
          onPressed: () => openJourneyTool(context, target),
          icon: Icon(icon, size: 19),
          label: Text(label),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (done)
          Card(
            color: theme.colorScheme.tertiaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(Icons.auto_awesome, size: 34),
                  Text(
                    interfaceText(context, "Alhamdulillah"),
                    style: theme.textTheme.headlineSmall,
                  ),
                  Text(
                    p.first == 1
                        ? interfaceText(context, "You completed {v0} {v1}.", [
                            p.rounds,
                            p.rounds == 1 ? "Khatmah" : "Khatmahs",
                          ])
                        : interfaceText(
                            context,
                            "You completed your reading plan.",
                          ),
                  ),
                  Text(
                    interfaceText(
                      context,
                      "{v0} pages · {v1} reading days · {v2}",
                      [
                        p.total,
                        p.log.length,
                        interfaceDuration(context, p.readingSeconds),
                      ],
                    ),
                  ),
                  Text(
                    interfaceText(context, "May Allah accept your recitation."),
                  ),
                  TextButton(
                    onPressed: () => reflect(context, db, DateTime.now()),
                    child: Text(
                      interfaceText(context, "Write a private reflection"),
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: newPlan,
                    child: Text(interfaceText(context, "Begin another plan")),
                  ),
                ],
              ),
            ),
          )
        else
          NextAssignment(db),
        Wrap(
          spacing: 8,
          runSpacing: 2,
          children: [
            if (!done) tool(Icons.tune, 'Adjust plan', RecoveryScreen(db)),
            tool(
              Icons.calendar_month_outlined,
              'My journey',
              JourneyScreen(db),
            ),
            tool(Icons.schedule, 'Reading routine', ScheduleSettings(db)),
            tool(Icons.menu_book_outlined, 'Print log', SessionLog(db)),
            tool(
              Icons.repeat_rounded,
              'Revision',
              SessionLog(db, revision: true),
            ),
            tool(Icons.text_fields, 'Mushaf & text', ReaderOptions(db)),
            if (!done)
              TextButton.icon(
                icon: Icon(db.paused ? Icons.play_arrow : Icons.pause),
                label: Text(
                  db.paused
                      ? interfaceText(context, "Resume")
                      : interfaceText(context, "Pause"),
                ),
                onPressed: () => Khatmah(db.prefs).pause(!db.paused),
              ),
          ],
        ),
        Text(
          interfaceText(context, "{v0} · {v1} · {v2}s minimum", [
            profile.label,
            p.rhythm.mode,
            db.minimumSeconds,
          ]),
          style: theme.textTheme.bodySmall,
        ),
        if (profile == ReaderProfile.printed)
          Text(
            interfaceText(
              context,
              "Log completed printed pages after each session.",
            ),
          ),
        if (profile == ReaderProfile.memory)
          Text(
            interfaceText(
              context,
              "New reading counts once. Keep review passes in Revision.",
            ),
          ),
        if (profile == ReaderProfile.tajweed)
          Text(
            interfaceText(context, "Hold a verse for audio and repetition."),
          ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class HomeJourney extends StatelessWidget {
  const HomeJourney(this.prefs, {super.key});
  final SharedPreferences prefs;
  @override
  Widget build(BuildContext context) =>
      NextAssignment(KhatmahStore(prefs), home: true);
}
