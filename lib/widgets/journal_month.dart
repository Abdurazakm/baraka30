import 'package:baraka30/services/interface_text.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/azkar_screen.dart' show dayKey, words;
import '../services/baraka_calendar.dart';
import 'dual_calendar.dart';

class JournalMonth extends StatelessWidget {
  const JournalMonth({
    super.key,
    required this.date,
    required this.prefs,
    required this.select,
    required this.hijri,
    required this.onHijriChanged,
  });
  final DateTime date;
  final SharedPreferences prefs;
  final ValueChanged<DateTime> select;
  final bool hijri;
  final ValueChanged<bool> onHijriChanged;

  @override
  Widget build(BuildContext context) {
    final shift = hijriShift(prefs);
    final month = CalendarMonth(date, hijri: hijri, shift: shift);
    final today = calendarDay(DateTime.now());
    final first = DateTime(2000);
    final entries = <String, DayMark>{};
    int days = 0;
    for (int i = 0; i < month.length; i++) {
      final day = calendarDay(month.first, i);
      if (day.isBefore(first) || day.isAfter(today)) continue;
      final key = dayKey(day);
      final saved = prefs.getStringList('journal.$key');
      if (saved == null || saved.isEmpty) continue;
      if (saved.contains('paused')) {
        entries[key] = DayMark(
          words(context, 'Paused', 'ዕረፍት'),
          icon: Icons.pause,
        );
      } else {
        days++;
        entries[key] = DayMark(
          words(context, 'Entry saved', 'ተመዝግቧል'),
          background: Theme.of(context).colorScheme.primaryContainer,
        );
      }
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Column(
          children: [
            DualCalendar(
              firstWeekday: calendarWeekStart(prefs),
              date: date,
              shift: shift,
              hijri: hijri,
              onHijriChanged: onHijriChanged,
              firstDate: first,
              lastDate: today,
              onSelect: select,
              mark: (d) => entries[dayKey(d)],
            ),
            const SizedBox(height: 10),
            Text(
              words(
                context,
                interfaceText(context, "Days with entries this month · {v0}", [
                  days,
                ]),
                'በዚህ ወር $days ቀናት ተመዝግበዋል',
              ),
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ],
        ),
      ),
    );
  }
}
