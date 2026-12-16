import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../screens/journal_gate.dart';
import '../../screens/reflections.dart';
import '../../services/app_language.dart';
import '../../services/baraka_calendar.dart';
import '../../widgets/dual_calendar.dart';
import 'insights.dart';
import 'store.dart';
import 'plan.dart';
import 'reminders.dart';

void reflect(
  BuildContext context,
  KhatmahStore db,
  DateTime date, {
  String? verse,
}) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => JournalGate(
        child: Reflections(db.prefs, dayId(date), initialVerse: verse),
      ),
    ),
  );
}

class JourneyScreen extends StatefulWidget {
  const JourneyScreen(this.store, {super.key});
  final KhatmahStore store;
  @override
  State<JourneyScreen> createState() => _JourneyScreenState();
}

class _JourneyScreenState extends State<JourneyScreen> {
  late DateTime month = civil(DateTime.now());
  bool annual = false, hijri = false;
  KhatmahStore get db => widget.store;
  Future<void> details(DateTime d) async {
    final key = dayId(d);
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: FractionallySizedBox(
          heightFactor: .72,
          child: ListenableBuilder(
            listenable: db,
            builder: (_, unused) {
              final p = db.plan;
              final ids =
                  p.pages.keys.where((id) => p.pages[id] == key).toList()
                    ..sort();
              final read = [
                ...db.archives,
                p,
              ].fold<int>(0, (sum, entry) => sum + (entry.log[key] ?? 0));
              final seconds = [...db.archives, p].fold<int>(
                0,
                (sum, plan) =>
                    sum +
                    plan.activity.entries
                        .where(
                          (e) =>
                              e.key.startsWith('$key/read/') ||
                              e.key.startsWith('$key/paper/'),
                        )
                        .fold<int>(0, (a, e) => a + e.value),
              );
              return ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                itemCount: ids.length + 1,
                itemBuilder: (_, i) {
                  if (i == 0) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          CalendarText(
                            AppStrings.of(sheet).language,
                            hijriShift(db.prefs),
                          ).dual(d),
                          style: Theme.of(sheet).textTheme.titleLarge,
                        ),
                        Text(
                          interfaceText(
                            context,
                            "{v0} pages · {v1} reading · {v2} listening",
                            [
                              read,
                              interfaceDuration(context, seconds),
                              interfaceDuration(
                                context,
                                db.prefs.getInt("listen.day.$key") ?? 0,
                              ),
                            ],
                          ),
                        ),
                        TextButton.icon(
                          icon: const Icon(Icons.edit_note),
                          label: Text(
                            interfaceText(context, "Private reflection"),
                          ),
                          onPressed: () => reflect(sheet, db, d),
                        ),
                        if (ids.isNotEmpty)
                          Text(
                            interfaceText(
                              context,
                              "Current plan · correct a page below",
                            ),
                          ),
                        for (final old in db.archives.where(
                          (a) => a.log.containsKey(key),
                        ))
                          ListTile(
                            title: Text(
                              interfaceText(context, "Archived · {v0}", [
                                dayId(old.opened ?? old.start),
                              ]),
                            ),
                            subtitle: Text(
                              pageRanges(
                                old.pages.keys
                                    .where((id) => old.pages[id] == key)
                                    .toList()
                                  ..sort(),
                                rounds: true,
                              ),
                            ),
                          ),
                      ],
                    );
                  }
                  final id = ids[i - 1];
                  return ListTile(
                    title: Text(
                      interfaceText(context, "Round {v0} · Page {v1}", [
                        (id - 1) ~/ 604 + 1,
                        KhatmahPlan.number(id),
                      ]),
                    ),
                    trailing: TextButton(
                      onPressed: db.paused
                          ? null
                          : () async {
                              final ok = await showDialog<bool>(
                                context: sheet,
                                builder: (c) => AlertDialog(
                                  title: Text(
                                    interfaceText(
                                      context,
                                      "Unmark page {v0}?",
                                      [KhatmahPlan.number(id)],
                                    ),
                                  ),
                                  content: Text(
                                    interfaceText(
                                      context,
                                      "This removes the credit for {v0} and updates your plan.",
                                      [key],
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(c),
                                      child: Text(
                                        interfaceText(context, "Keep"),
                                      ),
                                    ),
                                    FilledButton(
                                      onPressed: () => Navigator.pop(c, true),
                                      child: Text(
                                        interfaceText(context, "Unmark"),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                              if (ok == true) await db.mark(id, undo: true);
                            },
                      child: Text(interfaceText(context, "Unmark")),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: db,
    builder: (context, _) {
      final now = DateTime.now();
      final info = Insights(
        db.plan,
        db.archives,
        now,
        minimum: db.minimumSeconds,
      );
      final shift = hijriShift(db.prefs);
      final calendar = CalendarText(AppStrings.of(context).language, shift);
      final t = Theme.of(context);
      final scheme = t.colorScheme;
      final today = civil(now);
      final min = DateTime.utc(2000);
      CalendarMonth at(DateTime d) =>
          CalendarMonth(d, hijri: hijri, shift: shift);
      final period = at(month);
      final first = civil(period.first).isBefore(min)
          ? min
          : civil(period.first);
      final last = civil(period.last).isAfter(today)
          ? today
          : civil(period.last);
      final shown = daysBetween(first, last) + 1;
      final dates = List.generate(shown, (i) => dayId(calendarDay(first, i)));
      void navigate(DateTime d) => setState(() {
        final day = civil(d);
        month = day.isAfter(today)
            ? today
            : day.isBefore(min)
            ? min
            : day;
      });
      final read = dates.where(info.counts.containsKey).length;
      final complete = dates.where(info.met.contains).length;
      final total = dates.fold<int>(0, (sum, d) => sum + (info.counts[d] ?? 0));
      final listen = db.prefs
          .getKeys()
          .where((k) => k.startsWith('listen.day.'))
          .fold<int>(0, (sum, k) => sum + (db.prefs.getInt(k) ?? 0));
      Widget metric(String title, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          children: [
            Expanded(child: Text(interfaceText(context, title))),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: t.textTheme.titleSmall,
              ),
            ),
          ],
        ),
      );
      Color shade(String id) => info.met.contains(id)
          ? scheme.primary
          : info.counts.containsKey(id)
          ? scheme.tertiaryContainer
          : scheme.surfaceContainerHighest;
      DayMark mark(DateTime date) {
        final key = dayId(date);
        final hit = info.met.contains(key);
        final active = info.counts.containsKey(key);
        return DayMark(
          '${info.counts[key] ?? 0} pages${hit ? ", target reached" : ""}',
          icon: hit
              ? Icons.check
              : active
              ? Icons.circle
              : null,
          background: shade(key),
          foreground: hit
              ? scheme.onPrimary
              : active
              ? scheme.onTertiaryContainer
              : scheme.onSurfaceVariant,
        );
      }

      return Scaffold(
        appBar: AppBar(title: Text(interfaceText(context, "My Quran journey"))),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: false,
                    label: Text(interfaceText(context, "Month")),
                  ),
                  ButtonSegment(
                    value: true,
                    label: Text(interfaceText(context, "Year")),
                  ),
                ],
                selected: {annual},
                onSelectionChanged: (v) => setState(() => annual = v.first),
              ),
              if (annual) ...[
                Row(
                  children: [
                    IconButton(
                      tooltip: interfaceText(context, "Earlier"),
                      onPressed: period.year <= at(min).year
                          ? null
                          : () => navigate(period.move(-12)),
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Expanded(
                      child: Text(
                        hijri
                            ? '${period.year} ${calendar.era}'
                            : '${period.year}',
                        style: t.textTheme.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                    ),
                    IconButton(
                      tooltip: interfaceText(context, "Later"),
                      onPressed: period.year >= at(today).year
                          ? null
                          : () => navigate(period.move(12)),
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
                for (int m = 1; m <= 12; m++)
                  Builder(
                    builder: (c) {
                      final row = at(period.jump(period.year, m));
                      final d = civil(row.first);
                      final ids = [
                        for (int i = 0; i < row.length; i++)
                          dayId(calendarDay(d, i)),
                      ];
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        enabled:
                            !d.isAfter(today) && !civil(row.last).isBefore(min),
                        title: Text(
                          interfaceText(
                            context,
                            "{v0} · {v1} days read · {v2} goals",
                            [
                              calendar.title(d, hijri),
                              ids.where(info.counts.containsKey).length,
                              ids.where(info.met.contains).length,
                            ],
                          ),
                        ),
                        subtitle: Row(
                          children: [
                            for (final key in ids)
                              Expanded(
                                child: Container(
                                  height: 14,
                                  margin: const EdgeInsets.all(1),
                                  color: shade(key),
                                ),
                              ),
                          ],
                        ),
                        onTap: () => setState(() {
                          month = d.isBefore(min) ? min : d;
                          annual = false;
                        }),
                      );
                    },
                  ),
              ] else ...[
                DualCalendar(
                  firstWeekday: calendarWeekStart(db.prefs),
                  date: month,
                  shift: shift,
                  hijri: hijri,
                  onHijriChanged: (v) => setState(() => hijri = v),
                  firstDate: min,
                  lastDate: today,
                  highlightSelection: false,
                  onNavigate: navigate,
                  onSelect: (d) => details(civil(d)),
                  mark: mark,
                ),
                const SizedBox(height: 12),
                Text(
                  interfaceText(
                    context,
                    "{v0} pages · {v1} of {v2} days read · {v3}% consistency",
                    [total, read, shown, (100 * read / shown).round()],
                  ),
                ),
                Text(
                  interfaceText(
                    context,
                    "{v0} daily goals reached. Tap a date to review or correct it.",
                    [complete],
                  ),
                ),
              ],
              Wrap(
                spacing: 12,
                children: [
                  for (final e in [
                    (scheme.primary, 'Goal reached'),
                    (scheme.tertiaryContainer, 'Read'),
                    (scheme.surfaceContainerHighest, 'No log'),
                  ])
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.square_rounded, color: e.$1, size: 15),
                        Text(' ${e.$2}'),
                      ],
                    ),
                ],
              ),
              const Divider(height: 32),
              Text(
                interfaceText(context, "Across all plans"),
                style: t.textTheme.titleLarge,
              ),
              metric('Full Khatmahs', '${info.rounds}'),
              metric(
                'Pages logged',
                '${[...db.archives, db.plan].fold<int>(0, (n, p) => n + p.pages.length)}',
              ),
              metric(
                'Active streak',
                interfaceText(context, '{v0} days', [db.streak(now)]),
              ),
              metric(
                'Longest recorded streak',
                interfaceText(context, '{v0} days', [info.longest]),
              ),
              metric('Reading time', interfaceDuration(context, info.seconds)),
              metric('Listening', interfaceDuration(context, listen)),
              metric('Revision', interfaceDuration(context, info.revision)),
              if (info.seconds > 0)
                metric(
                  'Most consistent period',
                  '${info.preferred * 4}:00 – ${info.preferred * 4 + 4}:00',
                ),
              metric(
                info.learned ? 'Median page time' : 'Estimated page time',
                interfaceDuration(context, info.pace),
              ),
              if (info.prediction case final date?)
                metric('Projected finish', calendar.dual(date)),
              Text(
                interfaceText(
                  context,
                  "Time in view is an estimate. Sessions are capped at ten minutes per page. Listening and revision stay separate from page credits.",
                ),
              ),
              TextButton.icon(
                onPressed: () => reflect(context, db, now),
                icon: const Icon(Icons.edit_note),
                label: Text(interfaceText(context, "Private reflections")),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class SessionLog extends StatefulWidget {
  const SessionLog(this.db, {super.key, this.revision = false});
  final KhatmahStore db;
  final bool revision;
  @override
  State<SessionLog> createState() => _SessionLogState();
}

class _SessionLogState extends State<SessionLog> {
  late final plan = widget.db.plan;
  late bool revision = widget.revision;
  late int round = plan.round;
  late int from = KhatmahPlan.number(plan.next ?? plan.end);
  late int to = from;
  int minutes = 0, repeats = 1;
  bool busy = false;
  String? error;
  @override
  Widget build(BuildContext context) {
    Widget field(String label, int n, ValueChanged<int> update) => Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        initialValue: '$n',
        decoration: InputDecoration(
          labelText: interfaceText(context, label),
          border: const OutlineInputBorder(),
        ),
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(3),
        ],
        keyboardType: TextInputType.number,
        onChanged: (v) => setState(() => update(int.tryParse(v) ?? -1)),
      ),
    );
    final offset = (round - 1) * 604;
    final valid =
        from > 0 &&
        to >= from &&
        to <= 604 &&
        minutes >= 0 &&
        minutes <= 600 &&
        (revision ? repeats > 0 : offset + from >= plan.first);
    final ids = valid
        ? [
            for (int id = from + offset; id <= to + offset; id++)
              if (!plan.pages.containsKey(id)) id,
          ]
        : <int>[];
    return Scaffold(
      appBar: AppBar(title: Text(interfaceText(context, "Reading session"))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            SegmentedButton<bool>(
              segments: [
                ButtonSegment(
                  value: false,
                  label: Text(interfaceText(context, "Print log")),
                ),
                ButtonSegment(
                  value: true,
                  label: Text(interfaceText(context, "Revision")),
                ),
              ],
              selected: {revision},
              onSelectionChanged: (v) => setState(() => revision = v.first),
            ),
            const SizedBox(height: 18),
            Text(
              revision
                  ? interfaceText(
                      context,
                      "Record memorization practice separately. Repeating a page adds no Khatmah credit.",
                    )
                  : interfaceText(
                      context,
                      "Enter the Madani page range you finished. Previously credited pages are skipped.",
                    ),
            ),
            const SizedBox(height: 16),
            if (plan.rounds > 1)
              DropdownButton<int>(
                value: round,
                items: [
                  for (int i = 1; i <= plan.rounds; i++)
                    DropdownMenuItem(
                      value: i,
                      child: Text(interfaceText(context, "Round {v0}", [i])),
                    ),
                ],
                onChanged: (n) => setState(() => round = n!),
              ),
            field('First page', from, (v) => from = v),
            field('Last page', to, (v) => to = v),
            if (revision) field('Repetitions', repeats, (v) => repeats = v),
            field('Minutes spent (optional)', minutes, (v) => minutes = v),
            Text(
              !valid
                  ? interfaceText(
                      context,
                      "Check the range and time. Use pages 1–604.",
                    )
                  : revision
                  ? 'Pages $from–$to · $repeats passes'
                  : '${ids.length} new pages · ${pageRanges(ids)}',
            ),
            if (error != null) Text(error!),
            FilledButton(
              onPressed:
                  !valid ||
                      busy ||
                      !revision && (ids.isEmpty || widget.db.paused)
                  ? null
                  : () async {
                      setState(() => busy = true);
                      try {
                        final db = widget.db;
                        final date = DateTime.now();
                        if (!revision) {
                          if (!await db.setPages(ids, true)) {
                            throw StateError('Paused');
                          }
                        } else {
                          final key = 'practice.reading.${dayId(date)}';
                          await db.prefs.setStringList(key, [
                            ...?db.prefs.getStringList(key),
                            '$from–$to · $repeats passes · $minutes min',
                          ]);
                        }
                        if (minutes > 0) {
                          await db.logTime(
                            offset + from,
                            date,
                            minutes * 60,
                            revision ? 'revision' : 'paper',
                          );
                        }
                        if (revision && minutes == 0) await db.refresh();
                        if (context.mounted) Navigator.pop(context);
                      } catch (_) {
                        if (mounted) {
                          setState(() {
                            error = 'Check your plan and available storage.';
                            busy = false;
                          });
                        }
                      }
                    },
              child: Text(
                revision
                    ? interfaceText(context, "Save revision")
                    : interfaceText(context, "Confirm reading"),
              ),
            ),
            for (final key
                in (widget.db.prefs
                        .getKeys()
                        .where((k) => k.startsWith('practice.reading.'))
                        .toList()
                      ..sort())
                    .reversed
                    .take(14))
              ListTile(
                title: Text(key.substring(17)),
                subtitle: Text(widget.db.prefs.getStringList(key)!.join('\n')),
              ),
          ],
        ),
      ),
    );
  }
}
