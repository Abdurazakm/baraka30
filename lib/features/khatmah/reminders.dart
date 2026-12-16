import 'reminder_copy.dart';
import 'rhythm.dart';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';
import '../../services/prayer_schedule.dart';
import 'plan.dart';

const khatmahChannel = MethodChannel('baraka30/khatmah');
const prayerNames = ['Fajr', 'Dhuhr', 'Asr', 'Maghrib', 'Isha'];
const prayerAm = ['ፈጅር', 'ዙህር', 'ዐስር', 'መግሪብ', 'ዒሻ'];

/// Inputs are local calendar fields. The calculation engine returns instants.
class PrayerCalendar {
  PrayerCalendar(this.prefs);
  final SharedPreferences prefs;
  final _days = <DateTime, List<DateTime>>{};
  Object? _settings;
  List<DateTime> times(DateTime date) {
    final place = selectedPlace(prefs);
    if (place == null) return const [];
    final method = prayerMethod(prefs);
    final hanafi = prefs.getBool('prayer.hanafi') ?? false;
    final key = (place.latitude, place.longitude, method, hanafi);
    if (key != _settings) {
      _days.clear();
      _settings = key;
    }
    return _days.putIfAbsent(civil(date), () {
      final times = calculate(place, civil(date), hanafi, method: method);
      return times == null ? <DateTime>[] : schedule(times).values.toList();
    });
  }
}

String pageRanges(
  Iterable<int> ids, {
  bool rounds = false,
  bool am = false,
  String? roundLabel,
}) {
  final groups = <String>[];
  int? start, last;
  void flush() {
    if (start == null) return;
    final prefix = rounds
        ? '${roundLabel ?? (am ? "ዙር" : "R")}${(start - 1) ~/ 604 + 1} · '
        : '';
    final from = KhatmahPlan.number(start), to = KhatmahPlan.number(last!);
    groups.add('$prefix$from${from == to ? "" : "–$to"}');
  }

  for (final id in ids) {
    if (last == null || id != last + 1 || last % 604 == 0) {
      flush();
      start = id;
    }
    last = id;
  }
  flush();
  return groups.join(', ');
}

class ReadingWeek {
  ReadingWeek(KhatmahPlan plan, DateTime date) {
    for (var i = 1; i <= 7; i++) {
      final id = dayId(civil(date).subtract(Duration(days: i)));
      final count = plan.log[id] ?? 0;
      pages += count;
      if (count > 0) days++;
      final goal = plan.targets[id];
      if (goal != null && goal > 0 && count >= goal) met++;
    }
  }
  int pages = 0, days = 0, met = 0;
  String summary(ReminderCopy copy) => copy.week(days, met, pages);
}

DateTime reminderTime(DateTime date, Map row) {
  final minute = row['minute'] as int?;
  return minute == null
      ? DateTime.fromMillisecondsSinceEpoch(row['at'] as int)
      : DateTime(date.year, date.month, date.day, minute ~/ 60, minute % 60);
}

/// Project a no-more-reading scenario. Every credit or undo replaces this
/// entire projection in the same durable write as the page log.
Map<String, List<Map<String, Object>>> reminders(
  KhatmahPlan plan,
  DateTime now,
  List<DateTime> Function(DateTime) times, {
  bool am = false,
  String? language,
  List<int?>? delays,
  ReminderPreferences preferences = const ReminderPreferences(),
}) {
  final events = <String, List<Map<String, Object>>>{};
  if (plan.remaining == 0 ||
      (!plan.afterPrayer && plan.evening == null && !preferences.hasSchedule)) {
    return events;
  }
  final copy = ReminderCopy(language ?? (am ? 'am' : 'en'));
  final unread = plan.assignments.toList();
  final ranges = <int, String>{};
  String pages(int n) => ranges.putIfAbsent(n, () {
    final list = pageRanges(
      unread.take(min(n, 40)),
      rounds: plan.rounds > 1,
      roundLabel: copy.index < 0 ? 'R' : '${copy("Khatmah")} ',
    );
    return n > 40 ? '$list…' : list;
  });
  final first = civil(now).isBefore(plan.start) ? plan.start : civil(now);
  final count = max(1, min(plan.days, plan.on(first).daysLeft));
  final start = plan.opened ?? plan.start;
  int missed = 0;
  for (
    var prev = first.subtract(const Duration(days: 1));
    !prev.isBefore(start) && missed < 3;
    prev = prev.subtract(const Duration(days: 1))
  ) {
    final id = dayId(prev);
    if (plan.log.containsKey(id)) break;
    if (plan.rhythm.limits[id] != 0) missed++;
  }
  for (var d = 0; d < count; d++) {
    final date = first.add(Duration(days: d));
    final day = plan.on(date);
    final restart = preferences.easeBack && missed >= 3 && day.done == 0;
    final returning = missed > 0 && day.done == 0;
    if (day.done > 0) {
      missed = 0;
    } else if (day.target > 0) {
      missed++;
    }
    if (day.left == 0) continue;
    final entries = <Map<String, Object>>[];
    final balance = copy.balance(day.done, day.target, day.left);
    final prayers = plan.afterPrayer ? times(date) : <DateTime>[];
    final elapsed = date.difference(start).inDays;
    final review = preferences.review;
    final reviewDay =
        review != null &&
        elapsed >= 7 &&
        elapsed % 7 == 0 &&
        !preferences.quiet(review);
    if (restart) {
      // Choose just one enabled time. A scheduled weekly review takes
      // precedence so it isn't lost when the reader has been away.
      int? slot, minute;
      DateTime? at;
      void consider(int id, int m, [DateTime? instant]) {
        if (preferences.quiet(m) || minute != null && minute! <= m) return;
        slot = id;
        minute = m;
        at = instant;
      }

      if (reviewDay) {
        consider(10, review);
      } else {
        if (plan.evening != null) consider(5, plan.evening!);
        for (final e in preferences.routines.entries) {
          consider(6 + e.key, e.value);
        }
        for (var i = 0; i < min(5, prayers.length); i++) {
          final delay = delays == null ? 15 : delays[i];
          if (delay == null ||
              day.outstanding(i) == 0 ||
              preferences.style == 'Gentle' && i != 0 && i != 4) {
            continue;
          }
          final time = prayers[i].add(Duration(minutes: delay)).toLocal();
          if (civil(time) != date) continue;
          consider(i, time.hour * 60 + time.minute, time);
        }
      }
      if (slot != null) {
        final summary = reviewDay
            ? '${ReadingWeek(plan, date).summary(copy)}. '
            : '';
        events[dayId(date)] = [
          {
            'slot': slot!,
            if (at == null)
              'minute': minute!
            else
              'at': at!.millisecondsSinceEpoch,
            'title': copy('One page to restart'),
            'body': '$summary${copy.read(1, pages(1))} · $balance',
          },
        ];
      }
      continue;
    }
    final resume = copy.fill(
      'Resume on page #',
      KhatmahPlan.number(unread.first),
    );
    final firstBlock = List.generate(
      5,
      (i) => day.outstanding(i),
    ).firstWhere((n) => n > 0);
    void add(int slot, String title, String body, {DateTime? at, int? minute}) {
      final m = minute ?? at!.hour * 60 + at.minute;
      if (preferences.quiet(m)) return;
      entries.add({
        'slot': slot,
        if (minute != null)
          'minute': minute
        else
          'at': at!.millisecondsSinceEpoch,
        'title': title,
        'body': body,
      });
    }

    for (var i = 0; i < min(5, prayers.length); i++) {
      final delay = delays == null ? 15 : delays[i];
      if (delay == null ||
          (preferences.style == 'Gentle' && i != 0 && i != 4)) {
        continue;
      }
      final n = day.outstanding(i);
      if (n == 0) continue;
      final at = prayers[i].add(Duration(minutes: delay)).toLocal();
      // If an earlier block is still open, include it in the range needed
      // to catch up through this prayer. Gentle keeps the smaller step.
      final prior = max(0, day.before(i) - day.done);
      final through = preferences.style == 'Gentle' ? n : prior + n;
      final message = copy.read(through, pages(through));
      final body = preferences.style == 'Gentle'
          ? '${copy("When you’re ready")} · $message'
          : preferences.style == 'Focused'
          ? '$message · ${copy.fill("# left today", day.left)}'
          : returning
          ? '${copy("Welcome back")}. $message'
          : prior > 0
          ? '$message · ${copy.fill("# earlier pages still open", prior)}'
          : message;
      add(
        i,
        '${copy(prayerNames[i])} · ${plan.rounds}× ${copy("Khatmah")}',
        body,
        at: at,
      );
    }
    final evening = plan.evening;
    if (evening != null && !preferences.quiet(evening)) {
      add(5, copy('Today’s Quran goal'), '$balance. $resume.', minute: evening);
      if (preferences.followUp && evening + 45 < 1440) {
        add(
          11,
          copy('Today’s Quran goal'),
          '$balance. $resume.',
          minute: evening + 45,
        );
      }
    }
    for (final e in preferences.routines.entries) {
      add(
        6 + e.key,
        copy(ReminderPreferences.labels[e.key]),
        '${copy.read(firstBlock, pages(firstBlock))} · $balance',
        minute: e.value,
      );
    }
    if (reviewDay) {
      final week = ReadingWeek(plan, date);
      add(
        10,
        copy('Weekly review'),
        '${week.summary(copy)}. $resume.',
        minute: preferences.review,
      );
    }
    if (entries.isEmpty) continue;
    events[dayId(date)] = entries;
  }
  return events;
}

/// The home widget reads only the current day's projection, never a journal entry.
Map<String, String> widgetProjection(
  KhatmahPlan p,
  DateTime now, {
  bool paused = false,
  bool am = false,
}) {
  final entries = <String, String>{};
  final unread = p.assignments.toList();
  final labels = am ? prayerAm : prayerNames;
  final ranges = <int, String>{};
  for (int i = 0; i < max(1, min(p.days, p.on(now).daysLeft)); i++) {
    final date = civil(now).add(Duration(days: i));
    final d = p.on(date);
    final slot = List.generate(
      5,
      (i) => i,
    ).where((i) => d.outstanding(i) > 0).firstOrNull;
    String label;
    if (paused) {
      label = am ? 'ቆሟል' : 'Plan paused';
    } else if (slot == null) {
      label = p.remaining == 0
          ? (am ? 'ተጠናቋል' : 'Plan complete')
          : d.target == 0
          ? (am ? 'የእረፍት ቀን' : 'Rest day')
          : (am ? 'የዛሬ ግብ ተጠናቋል' : 'Today’s goal reached');
    } else {
      final n = d.outstanding(slot);
      final range = ranges.putIfAbsent(
        n,
        () => pageRanges(unread.take(min(n, 40)), rounds: p.rounds > 1, am: am),
      );
      label = '${labels[slot]} · $range${n > 40 ? "…" : ""}';
    }
    entries[dayId(date)] =
        '${d.done} / ${d.target} ${am ? "ገጾች" : "pages today"}\n$label';
  }
  return entries;
}
