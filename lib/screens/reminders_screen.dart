import '../services/app_language.dart';
import 'package:baraka30/services/interface_text.dart';
import '../widgets/recovery.dart';
import '../features/adhkar/dhikr_reminders.dart';
import '../services/prayer_schedule.dart';
import 'rhythm.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'azkar_screen.dart';
import '../services/notification_service.dart';

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});
  @override
  State<RemindersScreen> createState() => _RemindersState();
}

class _RemindersState extends State<RemindersScreen> with RecoverableLoad {
  SharedPreferences? prefs;
  bool busy = false;
  @override
  void initState() {
    super.initState();
    loadPreferences((v) => prefs = v);
  }

  Future<void> run(Future<void> Function() work) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await work();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              words(
                context,
                'Check notification permission and your prayer city, then retry.',
                'ማሳሰቢያ ማዘጋጀት አልተቻለም። የማሳወቂያ ፈቃድ ያረጋግጡ።',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    String t(String a, String b) => words(context, a, b);
    final p = prefs;
    final service = NotificationService.instance;
    final labels = [
      t('Suhoor', 'ሱሑር'),
      t('Iftar', 'ኢፍጣር'),
      t('Morning Azkar', 'የጠዋት አዝካር'),
      t('Evening Azkar', 'የማታ አዝካር'),
    ];
    final due = p == null
        ? <(String, String)>[]
        : dueToday(p, DateTime.now(), labels);
    return Scaffold(
      appBar: AppBar(title: Text(t('Daily reminders', 'ዕለታዊ ማሳሰቢያዎች'))),
      body: p == null
          ? loadFailure ?? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(18),
              children: [
                Text(
                  t(
                    'Your own daily times. Alerts may arrive late. Check local prayer and fasting times separately.',
                    'የግል ማሳሰቢያዎች። ማሳወቂያዎች ሊዘገዩ ይችላሉ። የሰላትና የጾም ሰዓት ለብቻው ያረጋግጡ።',
                  ),
                ),
                if (due.isNotEmpty)
                  ExpansionTile(
                    title: Text(
                      '${t("Earlier today", "ዛሬ ቀደም ብሎ")} · ${due.length}',
                    ),
                    children: [
                      for (final (key, title) in due)
                        ListTile(
                          title: Text(title),
                          subtitle: Text(p.getString(key)!),
                          trailing: IconButton(
                            tooltip: t('Dismiss today', 'ዛሬ አስወግድ'),
                            icon: const Icon(Icons.done),
                            onPressed: busy
                                ? null
                                : () => run(() async {
                                    await p.setString(
                                      'dismiss.$key',
                                      dayKey(DateTime.now()),
                                    );
                                  }),
                          ),
                        ),
                    ],
                  ),
                TextButton.icon(
                  icon: const Icon(Icons.sync),
                  label: Text(t('Refresh schedules', 'መርሐ ግብሩን አድስ')),
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          await service.initialize();
                          await service.restore();
                          await service.renewPrayers(force: true, strict: true);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  t('Schedules refreshed', 'መርሐ ግብሩ ታድሷል'),
                                ),
                              ),
                            );
                          }
                        }),
                ),
                const SizedBox(height: 16),
                if (NotificationService.supportsDhikr) DhikrReminders(p),
                for (int i = 0; i < labels.length; i++)
                  Builder(
                    builder: (ctx) {
                      final time = p.getString(NotificationService.keys[i]);
                      return Card(
                        child: ListTile(
                          leading: const Icon(Icons.schedule),
                          title: Text(labels[i]),
                          subtitle: Text(
                            time == NotificationService.cityTime
                                ? i == 0
                                      ? t(
                                          '30 min before Fajr',
                                          'ከፈጅር 30 ደቂቃ በፊት',
                                        )
                                      : t('At Maghrib', 'በመግሪብ')
                                : time ?? t('Tap to set', 'ለማዘጋጀት ይጫኑ'),
                          ),
                          trailing: time == null
                              ? null
                              : IconButton(
                                  tooltip: t('Turn off', 'አጥፋ'),
                                  icon: const Icon(
                                    Icons.notifications_off_outlined,
                                  ),
                                  onPressed: busy
                                      ? null
                                      : () => run(
                                          () => service.change(
                                            i,
                                            null,
                                            labels[i],
                                          ),
                                        ),
                                ),
                          onTap: busy
                              ? null
                              : () async {
                                  final selected = await showTimePicker(
                                    context: ctx,
                                    initialTime:
                                        service.parseTime(time) ??
                                        TimeOfDay.now(),
                                  );
                                  if (selected != null && mounted) {
                                    await run(
                                      () => service.change(
                                        i,
                                        selected,
                                        labels[i],
                                      ),
                                    );
                                  }
                                },
                        ),
                      );
                    },
                  ),
                Text(
                  t('Weekly & personal', 'ሳምንታዊ እና የግል'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                for (int i = 0; i < 13; i++)
                  if (i < 3 || p.containsKey('worship.name.$i'))
                    Builder(
                      builder: (ctx) {
                        final time = service.parseTime(
                          p.getString('worship.time.$i'),
                        );
                        final label = i < 3
                            ? interfaceText(
                                context,
                                NotificationService.weekly[i],
                              )
                            : p.getString('worship.name.$i')!;
                        Future<void> pick() async {
                          final value = await showTimePicker(
                            context: context,
                            initialTime: time ?? TimeOfDay.now(),
                          );
                          if (mounted && value != null) {
                            await run(() => service.setWorship(i, value));
                          }
                        }

                        return ListTile(
                          title: Text(label),
                          subtitle: Text(
                            time?.format(context) ??
                                t('Tap to set', 'ለማዘጋጀት ይጫኑ'),
                          ),
                          onTap: busy ? null : pick,
                          leading: i < 3
                              ? const Icon(Icons.date_range)
                              : IconButton(
                                  tooltip: t('Remove', 'አጥፋ'),
                                  onPressed: busy
                                      ? null
                                      : () => run(() async {
                                          await service.setWorship(i, null);
                                          await p.remove('worship.name.$i');
                                        }),
                                  icon: const Icon(Icons.delete_outline),
                                ),
                          trailing: Switch(
                            value: time != null,
                            onChanged: busy
                                ? null
                                : (on) => on
                                      ? pick()
                                      : run(() => service.setWorship(i, null)),
                          ),
                        );
                      },
                    ),
                if (!List.generate(
                  10,
                  (i) => i + 3,
                ).every((i) => p.containsKey('worship.name.$i')))
                  OutlinedButton.icon(
                    icon: const Icon(Icons.add),
                    label: Text(t('Add daily reminder', 'ዕለታዊ ማሳሰቢያ ጨምር')),
                    onPressed: busy
                        ? null
                        : () async {
                            var title = '';
                            final name = await showDialog<String>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                scrollable: true,
                                title: Text(
                                  t('Personal reminder', 'የግል ማሳሰቢያ'),
                                ),
                                content: TextField(
                                  autofocus: true,
                                  maxLength: 80,
                                  onChanged: (s) => title = s.trim(),
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(ctx),
                                    child: Text(t('Cancel', 'ሰርዝ')),
                                  ),
                                  FilledButton(
                                    onPressed: () {
                                      if (title.isNotEmpty) {
                                        Navigator.pop(ctx, title);
                                      }
                                    },
                                    child: Text(t('Choose time', 'ሰዓት ምረጥ')),
                                  ),
                                ],
                              ),
                            );
                            if (name == null || !context.mounted) return;
                            final time = await showTimePicker(
                              context: context,
                              initialTime: TimeOfDay.now(),
                            );
                            if (time == null || !mounted) return;
                            final i = List.generate(10, (i) => i + 3)
                                .firstWhere(
                                  (i) => !p.containsKey('worship.name.$i'),
                                );
                            await run(() async {
                              await p.setString('worship.name.$i', name);
                              await service.setWorship(i, time);
                            });
                          },
                  ),
                const Divider(),
                Text(
                  t('Quran after Salah', 'ከሰላት በኋላ ቁርአን'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  selectedPlace(p) == null
                      ? t(
                          'Choose a prayer city in Quick setup first.',
                          'በቅንብር ከተማ ይምረጡ።',
                        )
                      : t(
                          'Minutes after prayer. Open weekly to renew the next seven days.',
                          'ከሰላት በኋላ ደቂቃዎች። በየሳምንቱ ይክፈቱ።',
                        ),
                ),
                for (final key in prayerKeys)
                  ListTile(
                    title: Text(AppStrings.of(context).t('prayer_$key')),
                    trailing: DropdownButton<int>(
                      value: p.getInt('worship.$key') ?? -1,
                      items: [
                        for (final n in [-1, 0, 5, 10, 15, 20, 30, 45, 60])
                          DropdownMenuItem(
                            value: n,
                            child: Text(
                              n < 0
                                  ? t('Off', 'ጠፍቷል')
                                  : interfaceText(context, "+{v0} min", [n]),
                            ),
                          ),
                      ],
                      onChanged: busy
                          ? null
                          : (n) {
                              if (n != null) {
                                run(
                                  () => service.linkReading(
                                    key,
                                    n < 0 ? null : n,
                                  ),
                                );
                              }
                            },
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () => run(
                          () =>
                              service.preview(t('Test reminder', 'የሙከራ ማሳሰቢያ')),
                        ),
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: Text(t('Test my reminder', 'ማሳሰቢያ ሞክር')),
                ),
              ],
            ),
    );
  }
}
