import 'dart:math';
import 'plan.dart';
import 'rhythm.dart';

String readingDuration(int seconds) {
  if (seconds < 60) return '${seconds}s';
  final min = seconds ~/ 60;
  return min < 60 ? '$min min' : '${min ~/ 60} h ${min % 60} min';
}

extension Guidance on KhatmahPlan {
  int get usual =>
      rhythm.baseline > 0 ? rhythm.baseline : (total / days).ceil();
  // Compare against the original sequence of integer quotas. Multiplying
  // a rounded daily average by all remaining days hides early missed days.
  int behind(DateTime day) {
    final d = on(day);
    final left = d.daysLeft.clamp(1, days);
    final elapsed = days - left;
    final intended = rhythm.factor == 1
        ? left * (total ~/ days) + max(0, total % days - elapsed)
        : (total *
                  rhythm.totalUnits(civil(day), left) /
                  rhythm.totalUnits(start, days))
              .ceil();
    return max(0, remaining + d.done - intended.toInt());
  }

  KhatmahPlan recover(Recovery type, DateTime now, {int? custom, int? free}) {
    final day = civil(now);
    final d = on(day);
    final opening = remaining + d.done;
    final left = max(1, d.daysLeft);
    int length = days;
    var r = rhythm.edit(
      factor: 1,
      windows: {},
      baseline: usual,
      limits: {...rhythm.limits}..remove(dayId(day)),
    );
    switch (type) {
      case Recovery.gentle:
        break;
      case Recovery.freeDays:
        r = r.edit(
          factor: 2,
          free: free ?? (rhythm.free == 0 ? 96 : rhythm.free),
        );
      case Recovery.quick:
        final extra = behind(day);
        final span = min(left, 5);
        r = r.edit(
          windows: {
            for (int i = 0; i < span; i++)
              dayId(day.add(Duration(days: i))):
                  extra ~/ span + (i < extra % span ? 1 : 0),
          },
        );
      case Recovery.extend:
      case Recovery.custom:
        final pace = type == Recovery.extend ? usual : custom!;
        if (pace < 1) throw ArgumentError('Invalid pace');
        final required = max(1, (opening / pace).ceil());
        length = max(
          1,
          day.difference(start).inDays +
              (type == Recovery.extend ? max(left, required) : required),
        );
        if (length > 604) {
          throw RangeError('Choose a larger daily goal to fit 604 days.');
        }
        r = r.edit(baseline: pace);
    }
    return edit(days: length, rhythm: r);
  }

  KhatmahPlan light(DateTime date, int target) {
    final d = on(date);
    final limit = target.clamp(0, d.target);
    final extend = d.daysLeft <= 1 && d.done + remaining > limit;
    final length = extend ? civil(date).difference(start).inDays + 2 : days;
    if (length > 604) throw RangeError('The plan cannot extend past 604 days.');
    return edit(
      days: length,
      rhythm: rhythm.edit(limits: {...rhythm.limits, dayId(date): limit}),
    );
  }

  KhatmahPlan moveMissed(DateTime date, int firstAvailable) {
    final d = on(date);
    final future = [
      for (int i = 0; i < 5; i++) i < firstAvailable ? 0 : d.quotas[i],
    ];
    if (future.every((w) => w == 0)) future[4] = 1;
    // Reassign only unfinished pages. Earlier completed shares remain intact.
    final rest = splitPages(d.left, future);
    final quotas = [
      for (int i = 0; i < 5; i++) d.quotas[i] - d.outstanding(i) + rest[i],
    ];
    return edit(
      rhythm: rhythm.edit(styles: {...rhythm.styles, dayId(date): quotas}),
    );
  }

  int get completedRounds {
    int n = 0;
    for (int i = 0; i < rounds; i++) {
      if (i == 0 && first != 1) continue;
      bool complete = true;
      for (int id = i * 604 + 1; id <= (i + 1) * 604; id++) {
        if (!pages.containsKey(id)) {
          complete = false;
          break;
        }
      }
      if (complete) n++;
    }
    return n;
  }

  int get readingSeconds => activity.entries
      .where((e) => !e.key.contains('/revision/'))
      .fold(0, (s, e) => s + e.value);
}

class Insights {
  Insights(
    this.plan,
    Iterable<KhatmahPlan> history,
    this.now, {
    this.minimum = 30,
  }) {
    for (final p in [...history, plan]) {
      rounds += p.completedRounds;
      for (final e in p.log.entries) {
        counts[e.key] = (counts[e.key] ?? 0) + e.value;
        final target = p.targets[e.key];
        if (target != null && target > 0 && e.value >= target) met.add(e.key);
      }
      for (final e in p.activity.entries) {
        final fields = e.key.split('/');
        if (fields[1] == 'revision') {
          revision += e.value;
        } else {
          periods[int.parse(fields[2])].add(fields[0]);
          seconds += e.value;
        }
      }
      if (p.rhythm.profile == plan.rhythm.profile) {
        for (final entry in p.times.entries) {
          final date = p.pages[entry.key];
          if (date == null || date.isEmpty) continue;
          sampleDates.add(date);
          samples.add(entry.value);
        }
      }
    }
    final dates = counts.keys.toList()..sort();
    DateTime? previous;
    int run = 0;
    for (final key in dates) {
      final date = civil(DateTime.parse(key));
      run = previous != null && date.difference(previous).inDays == 1
          ? run + 1
          : 1;
      longest = max(longest, run);
      previous = date;
    }
  }
  final int minimum;
  final KhatmahPlan plan;
  final DateTime now;
  final counts = <String, int>{};
  final met = <String>{}, sampleDates = <String>{};
  final periods = List.generate(6, (_) => <String>{}), samples = <int>[];
  int rounds = 0, seconds = 0, revision = 0, longest = 0;
  bool get learned => sampleDates.length >= 3 && samples.length >= 5;
  int get pace {
    if (!learned) return max(minimum, plan.rhythm.profile.seconds);
    final recent = samples.reversed.take(60).toList()..sort();
    return max(minimum, recent[recent.length ~/ 2]);
  }

  int get pages => counts.values.fold(0, (a, b) => a + b);
  int get preferred =>
      periods.indexOf(periods.reduce((a, b) => a.length >= b.length ? a : b));
  int suggested(int minutes) => max(1, minutes * 60 ~/ pace);
  DateTime? get prediction {
    if (plan.remaining == 0) return civil(now);
    final elapsed = civil(now).difference(plan.opened ?? plan.start).inDays + 1;
    if (elapsed < 3 || plan.log.isEmpty) return null;
    final span = elapsed.clamp(1, 21);
    int n = 0;
    for (int i = 0; i < span; i++) {
      n += plan.log[dayId(civil(now).subtract(Duration(days: i)))] ?? 0;
    }
    if (n == 0) return null;
    return civil(now).add(Duration(days: (plan.remaining * span / n).ceil()));
  }
}
