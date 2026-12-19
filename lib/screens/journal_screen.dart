import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import 'package:flutter/services.dart';
import '../widgets/journal_month.dart';
import '../widgets/dual_calendar.dart';
import '../services/baraka_calendar.dart';
import 'journal_gate.dart';
import 'reflections.dart';
import '../features/adhkar/data/library.dart';
import '../features/adhkar/reader.dart';
import '../features/streak/store.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/app_language.dart';
import 'azkar_screen.dart';

class JournalScreen extends StatelessWidget {
  final DateTime? initial;
  final bool hijriFirst;
  const JournalScreen({super.key, this.initial, this.hijriFirst = false});
  @override
  Widget build(BuildContext context) =>
      JournalGate(child: _JournalBody(initial, hijriFirst));
}

class _JournalBody extends StatefulWidget {
  final DateTime? initial;
  final bool hijriFirst;
  const _JournalBody(this.initial, this.hijriFirst);
  @override
  State<_JournalBody> createState() => _JournalState();
}

class _JournalState extends State<_JournalBody> with RecoverableLoad {
  late DateTime date = widget.initial ?? DateTime.now();
  bool month = false;
  late bool hijri = widget.hijriFirst;
  SharedPreferences? prefs;
  @override
  void initState() {
    super.initState();
    loadPreferences((p) => prefs = p);
  }

  @override
  Widget build(BuildContext context) {
    final p = prefs;
    final s = AppStrings.of(context);
    String t(String a, String b) => words(context, a, b);
    final label = dayKey(date);
    final key = 'journal.$label';
    final values = p?.getStringList(key)?.toSet() ?? <String>{};
    final paused = values.contains('paused');
    final shift = hijriShift(p);
    final period = CalendarMonth(date, hijri: hijri, shift: shift);
    final start = month ? period.first : calendarDay(date, -6);
    final records = [
      for (int i = 0; i < (month ? period.day : 7); i++)
        p?.getStringList(
              'journal.${dayKey(DateTime(start.year, start.month, start.day + i))}',
            ) ??
            <String>[],
    ];
    final prayers = {
      'fajr': s.prayerFajr(),
      'dhuhr': s.prayerDhuhr(),
      'asr': s.prayerAsr(),
      'maghrib': s.prayerMaghrib(),
      'isha': s.prayerIsha(),
    };
    final habits = {
      'fast': t('Fasted', 'ጾምኩ'),
      'charity': t('Gave charity', 'ሰደቃ ሰጠሁ'),
      'lesson': t('Studied', 'ተማርኩ'),
      'dua': t('Personal dua', 'የግል ዱዓ'),
    };
    return Scaffold(
      appBar: AppBar(
        title: Text(t('My journal', 'የግል ማስታወሻ')),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.edit_note),
            label: Text(t('Reflections', 'ሀሳቦች')),
            onPressed: p == null
                ? null
                : () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => Reflections(p, label)),
                  ),
          ),
        ],
      ),
      body: p == null
          ? loadFailure ?? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  t(
                    'Optional • Encrypted locally on Android. Blank days have no meaning.',
                    'አማራጭ • በአንድሮይድ ላይ ተመስጥሮ ይቀመጣል። ባዶ ቀናት ፍርድ የላቸውም።',
                  ),
                ),
                JournalMonth(
                  date: date,
                  prefs: p,
                  select: (next) => setState(() => date = next),
                  hijri: hijri,
                  onHijriChanged: (v) => setState(() => hijri = v),
                ),
                OutlinedButton.icon(
                  icon: const Icon(Icons.date_range),
                  label: Text(
                    CalendarText(s.language, shift).dual(date),
                    textAlign: TextAlign.center,
                  ),
                  onPressed: () async {
                    final next = await showBarakaDatePicker(
                      firstWeekday: calendarWeekStart(p),
                      shift: shift,
                      hijriFirst: hijri,
                      context: context,
                      initialDate: date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime.now(),
                    );
                    if (mounted && next != null) {
                      setState(() => date = next);
                    }
                  },
                ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              label: Text(t('Last 7 days', 'ያለፉት 7 ቀናት')),
                              selected: !month,
                              onSelected: (_) => setState(() => month = false),
                            ),
                            ChoiceChip(
                              label: Text(t('Month to date', 'በዚህ ወር')),
                              selected: month,
                              onSelected: (_) => setState(() => month = true),
                            ),
                          ],
                        ),
                        Text(
                          month && hijri
                              ? '${CalendarText(s.language, shift).lunar(start)} – ${CalendarText(s.language, shift).lunar(date)}'
                              : '${dayKey(start)} – $label',
                          style: Theme.of(context).textTheme.labelLarge,
                        ),
                        for (final item in {
                          ...prayers,
                          ...habits,
                          'paused': t('Paused', 'ዕረፍት'),
                          'voluntary': t('Voluntary', 'የፈቃድ ጾም'),
                          'makeup': t('Make-up fast', 'ቀዳ ጾም'),
                        }.entries)
                          if (records.any((row) => row.contains(item.key)))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                '${item.value} · ${records.where((row) => row.contains(item.key)).length}',
                              ),
                            ),
                        if (records.every((row) => row.isEmpty))
                          Text(
                            t('No entries in this period', 'በዚህ ወቅት መዝገብ የለም'),
                          ),
                      ],
                    ),
                  ),
                ),
                SwitchListTile(
                  title: Text(t('Pause this day', 'ለዚህ ቀን አቁም')),
                  subtitle: Text(
                    t(
                      'Keep existing entries. No reason needed.',
                      'የተመዘገቡ ግቤቶች ይቆያሉ። ምክንያት አያስፈልግም።',
                    ),
                  ),
                  value: paused,
                  onChanged: (v) async {
                    if (v) {
                      values.add('paused');
                    } else {
                      values.remove('paused');
                    }
                    if (values.isEmpty) {
                      await p.remove(key);
                    } else {
                      await p.setStringList(key, values.toList());
                    }
                    if (mounted) setState(() {});
                  },
                ),
                if (!paused)
                  for (final group in [prayers, habits])
                    Card(
                      child: Column(
                        children: [
                          for (final e in group.entries)
                            CheckboxListTile(
                              value: values.contains(e.key),
                              title: Text(e.value),
                              onChanged: (v) async {
                                if (v == true) {
                                  values.add(e.key);
                                } else {
                                  values.remove(e.key);
                                  if (e.key == 'fast') {
                                    values.removeAll(['voluntary', 'makeup']);
                                  }
                                }
                                if (values.isEmpty) {
                                  await p.remove(key);
                                } else {
                                  await p.setStringList(key, values.toList());
                                }
                                if (mounted) setState(() {});
                              },
                            ),
                        ],
                      ),
                    ),
                if (!paused && values.contains('fast'))
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final item in {
                        'voluntary': t('Voluntary', 'የፈቃድ ጾም'),
                        'makeup': t('Make-up fast', 'ቀዳ ጾም'),
                      }.entries)
                        ChoiceChip(
                          label: Text(item.value),
                          selected: values.contains(item.key),
                          onSelected: (v) async {
                            values.removeAll(['voluntary', 'makeup']);
                            if (v) values.add(item.key);
                            await p.setStringList(key, values.toList());
                            if (mounted) setState(() {});
                          },
                        ),
                    ],
                  ),
                TextButton.icon(
                  icon: const Icon(Icons.delete_outline),
                  label: Text(t('Clear journal', 'የግል ማስታወሻ አጽዳ')),
                  onPressed: () async {
                    final yes = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text(
                          t('Delete all journal days?', 'ሁሉንም ቀናት ላጥፋ?'),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: Text(s.cancel()),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text(s.yes()),
                          ),
                        ],
                      ),
                    );
                    if (yes == true) {
                      await StreakStore(p).clearingDetails(() async {
                        for (final k
                            in p
                                .getKeys()
                                .where(
                                  (k) =>
                                      k.startsWith('journal.') ||
                                      k.startsWith('reflection.'),
                                )
                                .toList()) {
                          await p.remove(k);
                        }
                      });
                      if (mounted) setState(() {});
                    }
                  },
                ),
              ],
            ),
    );
  }
}

class TravelCounters extends StatefulWidget {
  const TravelCounters({super.key});
  @override
  State<TravelCounters> createState() => _TravelState();
}

class _TravelState extends State<TravelCounters> with RecoverableLoad {
  bool locked = false, awake = false;
  Future<void> keep(bool v) async {
    try {
      await const MethodChannel(
        'baraka30/reader',
      ).invokeMethod('configure', {'volume': false, 'awake': v});
      if (mounted) setState(() => awake = v);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              interfaceText(context, "Screen setting unavailable."),
            ),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    if (awake) keep(false);
    super.dispose();
  }

  SharedPreferences? prefs;
  @override
  void initState() {
    super.initState();
    loadPreferences((p) => prefs = p);
  }

  @override
  Widget build(BuildContext context) {
    String t(String a, String b) => words(context, a, b);
    final p = prefs;
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Pilgrimage counters', 'የሐጅ ቆጣሪዎች')),
        actions: [
          IconButton(
            tooltip: t('Keep screen on', 'ማያ ገጹ እንዲበራ አድርግ'),
            isSelected: awake,
            onPressed: () => keep(!awake),
            icon: Icon(awake ? Icons.light_mode : Icons.light_mode_outlined),
          ),
          IconButton(
            tooltip: locked
                ? t('Unlock counters', 'ቆጣሪዎችን ክፈት')
                : t('Lock counters', 'ቆጣሪዎችን ቆልፍ'),
            icon: Icon(locked ? Icons.lock : Icons.lock_open),
            onPressed: () => setState(() => locked = !locked),
          ),
        ],
      ),
      body: p == null
          ? loadFailure ?? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  t(
                    'Personal counters only. Tap after completing each trip.',
                    'የግል ቆጣሪዎች። እያንዳንዱን ጉዞ ሲጨርሱ ይጫኑ።',
                  ),
                ),
                ExpansionTile(
                  leading: const Icon(Icons.luggage_outlined),
                  title: Text(t('Prepare for travel', 'ለጉዞ ይዘጋጁ')),
                  children: [
                    for (final (k, en, am) in const [
                      (
                        'permit',
                        'Check permits and itinerary',
                        'ፈቃድና የጉዞ ዕቅድ ያረጋግጡ',
                      ),
                      ('meeting', 'Agree on a meeting point', 'መገናኛ ቦታ ይምረጡ'),
                      (
                        'offline',
                        'Keep directions available offline',
                        'የመንገድ መረጃ ያለ በይነመረብ ያስቀምጡ',
                      ),
                      (
                        'contacts',
                        'Keep contact details handy',
                        'የመገናኛ መረጃ ያዘጋጁ',
                      ),
                      (
                        'time',
                        'Confirm local time and prayer settings',
                        'የአካባቢውን ሰዓትና የሰላት ቅንብር ያረጋግጡ',
                      ),
                    ])
                      CheckboxListTile(
                        title: Text(t(en, am)),
                        value: p.getBool('trip.check.$k') ?? false,
                        onChanged: (v) async {
                          await p.setBool('trip.check.$k', v == true);
                          if (mounted) setState(() {});
                        },
                      ),
                  ],
                ),
                ExpansionTile(
                  leading: const Icon(Icons.menu_book),
                  title: Text(t('Travel & pilgrimage duas', 'የጉዞና የሐጅ ዱዓዎች')),
                  children: [
                    for (final (n, label) in const [
                      (96, 'Travel'),
                      (104, 'Rest stop'),
                      (105, 'Return home'),
                      (115, 'Talbiyah'),
                      (116, 'Black Stone'),
                      (117, 'Yemeni Corner'),
                      (118, 'Safa and Marwah'),
                      (119, 'Arafah'),
                      (120, 'Muzdalifah'),
                      (121, 'Mina'),
                    ])
                      ListTile(
                        title: Text(label),
                        subtitle: Text(
                          interfaceText(
                            context,
                            "Hisn al-Muslim · {v0} · Review pending",
                            [n],
                          ),
                        ),
                        onTap: () async {
                          final library = await AdhkarRepository.load();
                          if (!context.mounted) return;
                          await Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => AdhkarDetailScreen(
                                category: library.categories.firstWhere(
                                  (c) => c.id == n,
                                ),
                                store: ReadingStore(p),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
                for (final id in ['tawaf', 'sai'])
                  Builder(
                    builder: (ctx) {
                      final key = 'travel.$id';
                      final count = (p.getInt(key) ?? 0).clamp(0, 7);
                      void change(int amount) {
                        if (locked ||
                            amount < 0 ||
                            amount > 7 ||
                            (p.getInt(key) ?? 0).clamp(0, 7) != count) {
                          return;
                        }
                        if (amount == 7) {
                          HapticFeedback.heavyImpact();
                        } else {
                          HapticFeedback.selectionClick();
                        }
                        setState(() {
                          p.setInt(key, amount);
                        });
                      }

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            children: [
                              Text(
                                id == 'tawaf'
                                    ? t('Tawaf', 'ጠዋፍ')
                                    : t('Saʿi', 'ሰዕይ'),
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              Text(
                                '$count',
                                style: Theme.of(context).textTheme.displayLarge,
                              ),
                              LinearProgressIndicator(
                                value: count / 7,
                                minHeight: 7,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                count == 7
                                    ? '7 / 7 ✓'
                                    : id == 'tawaf'
                                    ? '${t("Circuit", "ዙር")} ${count + 1} / 7'
                                    : '${count + 1} / 7 · ${count.isEven ? "Safa → Marwah" : "Marwah → Safa"}',
                                style: Theme.of(ctx).textTheme.titleMedium,
                              ),
                              if (count < 7)
                                ExpansionTile(
                                  title: Text(
                                    id == 'tawaf'
                                        ? t(
                                            'Between the Yemeni Corner and the Black Stone',
                                            'በየመን ማዕዘንና በጥቁሩ ድንጋይ መካከል',
                                          )
                                        : count.isEven
                                        ? 'Safa'
                                        : 'Marwah',
                                  ),
                                  children: [
                                    Text(
                                      id == 'tawaf'
                                          ? 'رَبَّنَا آتِنَا فِي الدُّنْيَا حَسَنَةً وَفِي الْآخِرَةِ حَسَنَةً وَقِنَا عَذَابَ النَّارِ'
                                          : 'لَا إِلَهَ إِلَّا اللَّهُ وَحْدَهُ لَا شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ',
                                      textDirection: TextDirection.rtl,
                                      style: const TextStyle(
                                        fontSize: 23,
                                        height: 1.8,
                                        fontFamily: 'Amiri',
                                      ),
                                    ),
                                    Text(
                                      id == 'tawaf'
                                          ? interfaceText(
                                              context,
                                              "Quran 2:201 · Abu Dawud 1892",
                                            )
                                          : interfaceText(
                                              context,
                                              "Opening words of the remembrance at each hill. Make personal dua between repetitions. Muslim 1218a",
                                            ),
                                    ),
                                  ],
                                ),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size.fromHeight(70),
                                  textStyle: const TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                icon: const Icon(Icons.add),
                                onPressed: locked || count == 7
                                    ? null
                                    : () => change(count + 1),
                                label: Text(
                                  count == 7
                                      ? t('Completed', 'ተጠናቋል')
                                      : t('Count one', 'አንድ ጨምር'),
                                ),
                              ),
                              Wrap(
                                children: [
                                  TextButton(
                                    onPressed: !locked && count > 0
                                        ? () => change(count - 1)
                                        : null,
                                    child: Text(t('Undo', 'መልስ')),
                                  ),
                                  TextButton(
                                    onPressed: locked || count == 0
                                        ? null
                                        : () async {
                                            final ok = await showDialog<bool>(
                                              context: ctx,
                                              builder: (dialog) => AlertDialog(
                                                title: Text(
                                                  t(
                                                    'Reset this counter?',
                                                    'ቆጣሪውን ወደ ዜሮ ልመልስ?',
                                                  ),
                                                ),
                                                actions: [
                                                  TextButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                          dialog,
                                                          false,
                                                        ),
                                                    child: Text(
                                                      AppStrings.of(
                                                        dialog,
                                                      ).cancel(),
                                                    ),
                                                  ),
                                                  FilledButton(
                                                    onPressed: () =>
                                                        Navigator.pop(
                                                          dialog,
                                                          true,
                                                        ),
                                                    child: Text(
                                                      AppStrings.of(
                                                        dialog,
                                                      ).yes(),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                            if (ok == true && mounted) {
                                              change(0);
                                            }
                                          },
                                    child: Text(t('Reset', 'አጽዳ')),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
    );
  }
}
