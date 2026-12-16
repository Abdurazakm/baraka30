import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import '../services/notification_service.dart';
import '../services/daily_checklist.dart';
import 'personal_azkar.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import '../features/adhkar/reader_focus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/app_language.dart';
import '../services/baraka_calendar.dart';
import '../services/progress_reset_service.dart';

String words(BuildContext context, String en, String am) {
  final language = AppStrings.of(context).language;
  return language == AppLanguage.amharic ? am : language.localize(en);
}

String dayKey(DateTime day) => ProgressResetService.formatDate(day);
final dailyChanges = ValueNotifier<int>(0);

class AzkarScreen extends StatefulWidget {
  const AzkarScreen({super.key});
  @override
  State<AzkarScreen> createState() => _AzkarState();
}

class _AzkarState extends State<AzkarScreen>
    with RecoverableLoad, ReaderFocus<AzkarScreen> {
  SharedPreferences? prefs;
  late Timer timer;
  String day = dayKey(DateTime.now());
  @override
  void initState() {
    super.initState();
    loadPreferences((p) => prefs = p);
    timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (day != dayKey(DateTime.now())) {
        setState(() => day = dayKey(DateTime.now()));
      }
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Future<void> _pending = Future.value();

  Future<void> update(int index, int value, int target, {bool step = false}) {
    final requestedDay = day;
    final next = _pending.then((_) async {
      if (!mounted || requestedDay != day) return;
      final key = 'azkar.$requestedDay.$index';
      final count = step
          ? ((prefs!.getInt('$key.count') ?? 0) + value).clamp(0, target)
          : value;
      await _store(index, count, target);
    });
    _pending = next.catchError((Object error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              words(
                context,
                'Progress could not be saved',
                'ሂደቱን ማስቀመጥ አልተቻለም',
              ),
            ),
          ),
        );
      }
    });
    return _pending;
  }

  Future<void> _store(int index, int count, int target) async {
    final p = prefs!;
    final today = dayKey(DateTime.now());
    if (today != day) {
      setState(() => day = today);
      return;
    }
    final key = 'azkar.$day.$index';
    final before = p.getBool('$key.done') ?? false;
    await p.setInt('$key.target', target);
    await p.setInt('$key.count', count);
    final done = count == target;
    await p.setBool('$key.done', done);
    if (index < 2 && before != done) {
      await DailyChecklist.syncSessions(p, today);
      await NotificationService.instance.refreshSession(index);
    }
    if (index < 2) dailyChanges.value++;
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    String t(String a, String b) => words(context, a, b);
    // Session IDs are persisted. Append new entries without renumbering existing sessions.
    final sessions = {
      0: (t('Morning', 'ጠዋት'), Icons.wb_sunny_outlined),
      1: (t('Evening', 'ማታ'), Icons.nights_stay_outlined),
      2: (t('After prayer', 'ከሰላት በኋላ'), Icons.mosque_outlined),
      3: (t('Before sleep', 'ከመተኛት በፊት'), Icons.bed_outlined),
      4: (t('Waking up', 'ከእንቅልፍ ሲነሱ'), Icons.alarm),
      5: (t('After Adhan', 'ከአዛን በኋላ'), Icons.volume_up_outlined),
      6: (t('Before prayer', 'ከሰላት በፊት'), Icons.schedule),
    };
    final p = prefs;
    return Scaffold(
      appBar: AppBar(title: Text(t('Azkar', 'አዝካር'))),
      body: p == null
          ? loadFailure ?? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                FilledButton.icon(
                  onPressed: () => Navigator.pushNamed(context, '/dhikr'),
                  icon: const Icon(Icons.fingerprint),
                  label: Text(t('Open Tasbih', 'ተስቢሕ ክፈት')),
                ),
                const SizedBox(height: 20),
                Text(
                  t('My daily sessions', 'የዕለት ተዕለት ክፍለ ጊዜዎቼ'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  t(
                    'Mark a session after reciting. Optional targets are personal, not prescribed counts.',
                    'ካነበቡ በኋላ ምልክት ያድርጉ። የቁጥር ግቦቹ የግል ምርጫ ናቸው።',
                  ),
                ),
                const SizedBox(height: 12),
                for (final i in [
                  if (DateTime.now().hour >= 15) ...[1, 0] else ...[0, 1],
                  5,
                  6,
                  2,
                  3,
                  4,
                ])
                  Builder(
                    builder: (context) {
                      final key = 'azkar.$day.$i';
                      final count = p.getInt('$key.count') ?? 0;
                      final target =
                          p.getInt('$key.target') ??
                          p.getInt('azkar.goal.$i') ??
                          1;
                      final done = count >= target;
                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    backgroundColor: i == 0
                                        ? Theme.of(
                                            context,
                                          ).colorScheme.tertiaryContainer
                                        : Theme.of(
                                            context,
                                          ).colorScheme.primaryContainer,
                                    foregroundColor: i == 0
                                        ? Theme.of(
                                            context,
                                          ).colorScheme.onTertiaryContainer
                                        : Theme.of(
                                            context,
                                          ).colorScheme.onPrimaryContainer,
                                    child: Icon(sessions[i]!.$2),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      sessions[i]!.$1,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: t('Personal target', 'የግል ግብ'),
                                    icon: const Icon(Icons.tune),
                                    onPressed: () async {
                                      final result = await showDialog<int>(
                                        context: context,
                                        builder: (ctx) {
                                          final form = GlobalKey<FormState>();
                                          int? goal = target;
                                          return AlertDialog(
                                            title: Text(
                                              t('Personal target', 'የግል ግብ'),
                                            ),
                                            scrollable: true,
                                            content: Form(
                                              key: form,
                                              child: TextFormField(
                                                initialValue: target.toString(),
                                                validator: (_) =>
                                                    goal == null ||
                                                        goal! < 1 ||
                                                        goal! < count ||
                                                        goal! > 9999
                                                    ? t(
                                                        interfaceText(
                                                          context,
                                                          "Enter a number from {v0} to 9999",
                                                          [
                                                            count > 0
                                                                ? count
                                                                : 1,
                                                          ],
                                                        ),
                                                        'ከ${count > 0 ? count : 1} እስከ 9999 ያስገቡ',
                                                      )
                                                    : null,
                                                autofocus: true,
                                                keyboardType:
                                                    TextInputType.number,
                                                decoration: InputDecoration(
                                                  hintText:
                                                      '${count > 0 ? count : 1} – 9999',
                                                ),
                                                onChanged: (s) =>
                                                    goal = int.tryParse(s),
                                              ),
                                            ),
                                            actions: [
                                              TextButton(
                                                onPressed: () =>
                                                    Navigator.pop(ctx),
                                                child: Text(
                                                  AppStrings.of(ctx).cancel(),
                                                ),
                                              ),
                                              FilledButton(
                                                onPressed: () {
                                                  if (form.currentState!
                                                      .validate()) {
                                                    Navigator.pop(ctx, goal);
                                                  }
                                                },
                                                child: Text(
                                                  AppStrings.of(ctx).ok(),
                                                ),
                                              ),
                                            ],
                                          );
                                        },
                                      );
                                      if (mounted && result != null) {
                                        await p.setInt('azkar.goal.$i', result);
                                        if (mounted && key == 'azkar.$day.$i') {
                                          await update(i, count, result);
                                        }
                                      }
                                    },
                                  ),
                                ],
                              ),
                              TextButton.icon(
                                label: Text(t('My entries', 'የግል ጽሑፎቼ')),
                                icon: const Icon(Icons.library_books_outlined),
                                onPressed: () async {
                                  final completed =
                                      await Navigator.push<String>(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) => PersonalAzkar(
                                            label: sessions[i]!.$1,
                                            session: i,
                                            prefs: p,
                                          ),
                                        ),
                                      );
                                  if (mounted &&
                                      day == completed &&
                                      day == dayKey(DateTime.now()) &&
                                      !done) {
                                    await update(i, target, target);
                                  }
                                },
                              ),
                              if (target > 1)
                                LinearProgressIndicator(value: count / target),
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton.tonalIcon(
                                      style: FilledButton.styleFrom(
                                        disabledForegroundColor: Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                      ),
                                      onPressed: done
                                          ? null
                                          : () => update(
                                              i,
                                              1,
                                              target,
                                              step: true,
                                            ),
                                      icon: Icon(
                                        done ? Icons.check_circle : Icons.add,
                                      ),
                                      label: Text(
                                        done
                                            ? t('Completed', 'ተጠናቋል')
                                            : target == 1
                                            ? t('Mark complete', 'አጠናቅቄያለሁ')
                                            : '$count / $target',
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: t('Undo', 'መልስ'),
                                    onPressed: count == 0
                                        ? null
                                        : () =>
                                              update(i, -1, target, step: true),
                                    icon: const Icon(Icons.undo),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 16),
                Text(
                  t('Last 7 days', 'ያለፉት 7 ቀናት'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                for (int d = 0; d < 7; d++)
                  Builder(
                    builder: (context) {
                      final now = DateTime.now();
                      final day = calendarDay(now, -d);
                      final date = dayKey(day);
                      final done = [
                        for (int i = 0; i < 2; i++)
                          if (p.getBool('azkar.$date.$i.done') ?? false)
                            sessions[i]!.$1,
                      ];
                      return ListTile(
                        title: Text(
                          CalendarText(
                            AppStrings.of(context).language,
                            hijriShift(p),
                          ).dual(day),
                        ),
                        subtitle: Text(done.isEmpty ? '—' : done.join(' • ')),
                      );
                    },
                  ),
              ],
            ),
    );
  }
}
