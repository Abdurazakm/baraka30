import '../services/language_catalog.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/daily_checklist.dart';
import '../services/notification_service.dart';
import 'azkar_screen.dart';
export '../services/baraka_calendar.dart' show upcomingDates;

String eventName(BuildContext context, String event) => words(
  context,
  event,
  const {
        'Ashura': 'ዓሹራ',
        'Ramadan': 'ረመዳን',
        'Eid al-Fitr': 'ዒድ አልፈጥር',
        'Day of Arafah': 'የዐረፋ ቀን',
        'Eid al-Adha': 'ዒድ አልአድሓ',
        'Ayyam al-Beed': 'ነጭ ቀናት',
        'Days of Tashriq': 'የተሽሪቅ ቀናት',
        'Seek Laylat al-Qadr · odd night': 'ለይለተል ቀድርን ይፈልጉ · ያልተጋመደ ሌሊት',
      }[event] ??
      event,
);

List<(String, String)> dueToday(
  SharedPreferences p,
  DateTime now,
  List<String> labels,
) {
  final date = dayKey(now);
  final due = <(String, String)>[];
  void check(String key, String title) {
    final time = NotificationService.instance.parseTime(p.getString(key));
    if (time == null ||
        time.hour * 60 + time.minute > now.hour * 60 + now.minute ||
        p.getString('dismiss.$key') == date) {
      return;
    }
    due.add((key, title));
  }

  for (int i = 0; i < 4; i++) {
    if (i >= 2 && DailyChecklist.sessionDone(p, date, i - 2)) continue;
    check(NotificationService.keys[i], labels[i]);
  }
  for (int i = 0; i < 13; i++) {
    if (i < 3 && now.weekday != [5, 1, 4][i]) continue;
    check(
      'worship.time.$i',
      i < 3
          ? InterfaceLanguage.fromCode(
              p.getString('app_language_code'),
            ).localize(NotificationService.weekly[i])
          : p.getString('worship.name.$i') ?? 'Baraka',
    );
  }
  return due;
}
