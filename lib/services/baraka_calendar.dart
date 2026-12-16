import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_language.dart';

/// Store and compare civil dates. The local adjustment affects only the Hijri
/// representation, including which civil day starts a Hijri month.
int hijriShift(SharedPreferences? prefs) =>
    (prefs?.getInt('calendar.shift') ?? 0).clamp(-2, 2);

int? calendarWeekStart(SharedPreferences? prefs) {
  final day = prefs?.getInt('calendar.firstWeekday');
  return const [0, 1, 6].contains(day) ? day : null;
}

DateTime calendarDay(DateTime date, [int offset = 0]) =>
    DateTime(date.year, date.month, date.day + offset);

int daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

HijriCalendar hijriOn(DateTime date, int shift) =>
    HijriCalendar.fromDate(calendarDay(date, shift));

DateTime _civilOn(int year, int month, int day, int shift) =>
    calendarDay(HijriCalendar().hijriToGregorian(year, month, day), -shift);

// The grid and the agenda share one set of annual dates. Ramadan also
// appears throughout the month in day details.
const _annualDates = {
  (1, 10): 'Ashura',
  (9, 1): 'Ramadan',
  (10, 1): 'Eid al-Fitr',
  (12, 9): 'Day of Arafah',
  (12, 10): 'Eid al-Adha',
};

bool isEid(String name) => name == 'Eid al-Fitr' || name == 'Eid al-Adha';

List<String> observances(int month, int day) => [
  ?_annualDates[(month, day)],
  if (month == 9 && day > 1) 'Ramadan',
  if (month == 9 && day >= 21 && day.isOdd) 'Seek Laylat al-Qadr · odd night',
  if (day >= 13 && day <= 15) 'Ayyam al-Beed',
  if (month == 12 && day >= 11 && day <= 13) 'Days of Tashriq',
];

/// One occurrence per occasion, starting today. Use calendar dates instead
/// of elapsed hours, including when the clock changes or a year ends.
List<(DateTime, String)> upcomingDates(DateTime start, int shift) {
  final today = calendarDay(start);
  if (today.year > 2050) return [];
  final year = hijriOn(today, shift).hYear;
  final events = <(DateTime, String)>[];
  for (final entry in _annualDates.entries) {
    final (month, day) = entry.key;
    var date = _civilOn(year, month, day, shift);
    if (date.isBefore(today)) date = _civilOn(year + 1, month, day, shift);
    if (date.year <= 2050) events.add((date, entry.value));
  }
  return events..sort((a, b) => a.$1.compareTo(b.$1));
}

class CalendarMonth {
  CalendarMonth(DateTime date, {required this.hijri, required this.shift}) {
    if (hijri) {
      final h = hijriOn(date, shift);
      year = h.hYear;
      month = h.hMonth;
      day = h.hDay;
      length = h.lengthOfMonth;
    } else {
      year = date.year;
      month = date.month;
      day = date.day;
      length = DateTime(year, month + 1, 0).day;
    }
    first = calendarDay(date, 1 - day);
  }

  final bool hijri;
  final int shift;
  late final int year, month, day, length;
  late final DateTime first;
  DateTime get last => calendarDay(first, length - 1);

  /// Keep the day number when possible, including on 29-day Hijri months.
  DateTime jump(int newYear, int newMonth) {
    final start = hijri
        ? _civilOn(newYear, newMonth, 1, shift)
        : DateTime(newYear, newMonth);
    final target = CalendarMonth(start, hijri: hijri, shift: shift);
    return calendarDay(start, day.clamp(1, target.length) - 1);
  }

  DateTime move(int count) {
    final index = year * 12 + month - 1 + count;
    return jump(index ~/ 12, index % 12 + 1);
  }
}

class CalendarText {
  CalendarText(this.language, this.shift);
  final AppLanguage language;
  final int shift;
  late final locale = DateFormat.localeExists(language.code)
      ? language.code
      : 'en';
  late final full = _date(DateFormat.yMMMMEEEEd(locale));
  // Some intl builds omit om, ti and so. Never display English names there.
  DateFormat _date(DateFormat format) =>
      locale == language.code ? format : _RegionalDate(format, language);
  late final short = _date(DateFormat.yMMMEd(locale));
  late final monthYear = _date(DateFormat.yMMMM(locale));
  late final weekdays = locale == language.code
      ? full.dateSymbols.SHORTWEEKDAYS
      : [language.weekdays.last, ...language.weekdays.take(6)];
  late final weekdayNames = locale == language.code
      ? full.dateSymbols.WEEKDAYS
      : full.dateSymbols.WEEKDAYS.map(language.localize).toList();

  String get era => switch (language) {
    AppLanguage.arabic => 'هـ',
    AppLanguage.amharic => 'አህ',
    _ => 'AH',
  };

  String monthName(int month, bool hijri) {
    if (!hijri) {
      return locale == language.code
          ? full.dateSymbols.MONTHS[month - 1]
          : language.localize(full.dateSymbols.MONTHS[month - 1]);
    }
    final names = switch (language) {
      AppLanguage.arabic => const [
        'محرم',
        'صفر',
        'ربيع الأول',
        'ربيع الآخر',
        'جمادى الأولى',
        'جمادى الآخرة',
        'رجب',
        'شعبان',
        'رمضان',
        'شوال',
        'ذو القعدة',
        'ذو الحجة',
      ],
      AppLanguage.amharic => const [
        'ሙሐረም',
        'ሰፈር',
        'ረቢዐል አወል',
        'ረቢዐል አኺር',
        'ጁማደል ኡላ',
        'ጁማደል አኺራ',
        'ረጀብ',
        'ሻዕባን',
        'ረመዳን',
        'ሸዋል',
        'ዙልቃዕዳ',
        'ዙልሒጃ',
      ],
      AppLanguage.oromo => const [
        'Muharram',
        'Safar',
        'Rabiiʼul Awwal',
        'Rabiiʼus Saanii',
        'Jumaadal Uulaa',
        'Jumaadas Saanii',
        'Rajab',
        'Shaʼbaan',
        'Ramadaana',
        'Shawwaal',
        'Zulqiʼadaa',
        'Zulhijjaa',
      ],
      AppLanguage.tigrinya => const [
        'ሙሓረም',
        'ሰፈር',
        'ረቢዕ ቀዳማይ',
        'ረቢዕ ካልኣይ',
        'ጁማዳ ቀዳማይ',
        'ጁማዳ ካልኣይ',
        'ረጀብ',
        'ሻዕባን',
        'ረመዳን',
        'ሸዋል',
        'ዙልቃዕዳ',
        'ዙልሒጃ',
      ],
      AppLanguage.somali => const [
        'Muxarram',
        'Safar',
        'Rabiicul Awal',
        'Rabiicul Aakhir',
        'Jumaadal Uula',
        'Jumaadal Aakhira',
        'Rajab',
        'Shacbaan',
        'Ramadaan',
        'Shawwaal',
        'Dulqacda',
        'Dulxijja',
      ],
      _ => const [
        'Muharram',
        'Safar',
        'Rabi I',
        'Rabi II',
        'Jumada I',
        'Jumada II',
        'Rajab',
        "Sha'ban",
        'Ramadan',
        'Shawwal',
        "Dhu al-Qi'dah",
        'Dhu al-Hijjah',
      ],
    };
    return names[month - 1];
  }

  String lunar(DateTime date) {
    final h = hijriOn(date, shift);
    return lunarLabel(h);
  }

  String lunarLabel(HijriCalendar h) =>
      '${h.hDay} ${monthName(h.hMonth, true)} ${h.hYear} $era';

  String monthSpan(DateTime first, DateTime last, bool hijri) {
    final a = CalendarMonth(first, hijri: hijri, shift: shift);
    final b = CalendarMonth(last, hijri: hijri, shift: shift);
    if (a.year != b.year) {
      return '${title(first, hijri)} – ${title(last, hijri)}';
    }
    if (a.month == b.month) return title(first, hijri);
    return '${monthName(a.month, hijri)} – ${title(last, hijri)}';
  }

  String dual(DateTime date) => '${short.format(date)} · ≈ ${lunar(date)}';

  String title(DateTime date, bool hijri) {
    if (!hijri) return monthYear.format(date);
    final h = hijriOn(date, shift);
    return '${monthName(h.hMonth, true)} ${h.hYear} $era';
  }
}

class _RegionalDate extends DateFormat {
  _RegionalDate(this.base, this.language) : super(null, 'en');
  final DateFormat base;
  final AppLanguage language;

  @override
  String format(DateTime date) {
    final symbols = base.dateSymbols;
    final weekday = date.weekday % 7;
    final month = date.month - 1;
    final dayName = language.localize(symbols.WEEKDAYS[weekday]);
    final monthName = language.localize(symbols.MONTHS[month]);
    if (base.pattern == DateFormat.yMMMM('en').pattern) {
      return '$monthName ${date.year}';
    }
    final short = base.pattern == DateFormat.yMMMEd('en').pattern;
    final day = short ? language.weekdays[date.weekday - 1] : dayName;
    return '$day, ${date.day} $monthName ${date.year}';
  }
}
