import 'package:flutter/material.dart';

import 'perpetual.dart';
import 'quick_dhikr.dart';

class DhikrWeek extends StatefulWidget {
  const DhikrWeek(this.settings, {super.key});
  final PerpetualDhikr settings;
  @override
  State<DhikrWeek> createState() => _DhikrWeekState();
}

class _DhikrWeekState extends State<DhikrWeek> with WidgetsBindingObserver {
  Map<String, int>? days;
  Map<String, int> phrases = {};
  bool failed = false;
  bool expanded = false;
  String t(String en, String am, String ar) => dhikrLabel(context, en, am, ar);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    QuickDhikr.total.addListener(refresh);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    QuickDhikr.total.removeListener(refresh);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> refresh() async {
    if (!expanded) return;
    try {
      final raw = await QuickDhikr.channel.invokeMapMethod<String, dynamic>(
        'week',
      );
      if (raw == null) throw const FormatException();
      final daily = <String, int>{};
      final totals = <String, int>{};
      for (final day in raw.entries) {
        final counts = Map<String, int>.from(day.value);
        daily[day.key] = counts.values.fold(0, (a, b) => a + b);
        for (final item in counts.entries) {
          totals[item.key] = (totals[item.key] ?? 0) + item.value;
        }
      }
      if (mounted) {
        setState(() {
          days = daily;
          phrases = totals;
          failed = false;
        });
      }
    } on Object {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final counts = days;
    final total = phrases.values.fold(0, (a, b) => a + b);
    final frequent =
        widget.settings.phrases.where((p) => phrases.containsKey(p.id)).toList()
          ..sort((a, b) => phrases[b.id]!.compareTo(phrases[a.id]!));
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.auto_stories_outlined),
        title: Text(t('Weekly reflection', 'ሳምንታዊ ግምገማ', 'تأمل أسبوعي')),
        subtitle: Text(
          t(
            'Last 7 days · Only on this device',
            'ያለፉት 7 ቀናት · በዚህ ስልክ ብቻ',
            'آخر ٧ أيام · على هذا الجهاز فقط',
          ),
        ),
        onExpansionChanged: (v) {
          expanded = v;
          refresh();
        },
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          if (failed)
            TextButton(
              onPressed: refresh,
              child: Text(t('Retry', 'ደግመው ይሞክሩ', 'إعادة المحاولة')),
            )
          else if (counts == null)
            const LinearProgressIndicator()
          else ...[
            Text(
              '$total ${t("recitations", "ዚክሮች", "ذكرًا")}',
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 12),
            for (final entry in counts.entries)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 72,
                      child: Text(
                        MaterialLocalizations.of(
                          context,
                        ).formatShortDate(DateTime.parse(entry.key)),
                      ),
                    ),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: entry.value / (total == 0 ? 1 : total),
                        borderRadius: BorderRadius.circular(12),
                        minHeight: 7,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text('${entry.value}'),
                  ],
                ),
              ),
            if (frequent.isNotEmpty) ...[
              const Divider(height: 28),
              Text(
                t('Often recited', 'ብዙ ጊዜ የተነበቡ', 'أذكار تكررت كثيرًا'),
                style: theme.textTheme.titleSmall,
              ),
              for (final p in frequent.take(3))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    p.arabic,
                    style: const TextStyle(
                      fontSize: 20,
                      fontFamily: 'NotoNaskhArabic',
                    ),
                  ),
                  trailing: Text('${phrases[p.id]}'),
                  onTap: () => QuickDhikr.show(context, p),
                ),
            ],
            Text(
              t(
                'Counts from reminders, Quick Tasbih and the widget.',
                'ከማሳሰቢያ፣ ከፈጣን ተስቢሕና ከመግብሩ።',
                'من التذكيرات والتسبيح السريع والأداة.',
              ),
              style: theme.textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}
