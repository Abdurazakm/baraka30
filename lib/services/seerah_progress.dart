import 'package:shared_preferences/shared_preferences.dart';

/// Local calendar days, independent of daylight saving changes.
DateTime studyDate(DateTime now) => DateTime.utc(now.year, now.month, now.day);
String studyDay(DateTime now) =>
    studyDate(now).toIso8601String().split('T').first;

class RecallPlan {
  const RecallPlan(this.last, this.step, this.outcome);
  final DateTime last;
  final int step;
  final String outcome;
  static const intervals = [1, 3, 7, 14, 30];
  DateTime get due => last.add(Duration(days: intervals[step]));
  bool isDue(DateTime now) => !due.isAfter(studyDate(now));
  List<String> encode() => [studyDay(last), '$step', outcome];

  static RecallPlan? parse(List<String>? value) {
    if (value == null || value.length != 3) return null;
    final date = DateTime.tryParse(value.first);
    final step = int.tryParse(value[1]);
    if (date == null ||
        studyDay(date) != value.first ||
        step == null ||
        step < 0 ||
        step >= intervals.length ||
        !const {'read', 'again', 'remembered'}.contains(value.last)) {
      return null;
    }
    return RecallPlan(studyDate(date), step, value.last);
  }

  /// Practising early never pushes out tomorrow's review. A miss always resets it.
  RecallPlan answer(DateTime now, bool remembered) {
    if (!remembered) return RecallPlan(studyDate(now), 0, 'again');
    if (!isDue(now)) return this;
    return RecallPlan(
      studyDate(now),
      (step + 1).clamp(0, intervals.length - 1),
      'remembered',
    );
  }
}

class SeerahProgress {
  SeerahProgress(this.prefs, {DateTime Function()? clock})
    : clock = clock ?? DateTime.now;
  final SharedPreferences prefs;
  final DateTime Function() clock;
  Set<String> values(String key) =>
      (prefs.getStringList('seerah.$key') ?? []).toSet();
  RecallPlan? review(int id) =>
      RecallPlan.parse(prefs.getStringList('seerah.review.$id'));
  List<int> due(int total) {
    final now = clock();
    final finished = {...values('read'), ...values('quiz')};
    final dates = <int, DateTime>{};
    for (var i = 0; i < total; i++) {
      final plan = review(i);
      if (plan?.isDue(now) ?? finished.contains('$i')) {
        dates[i] = plan?.due ?? studyDate(now);
      }
    }
    return dates.keys.toList()..sort((a, b) {
      final order = dates[a]!.compareTo(dates[b]!);
      return order == 0 ? a.compareTo(b) : order;
    });
  }

  Future<void> _add(String key, String value) =>
      prefs.setStringList('seerah.$key', (values(key)..add(value)).toList());
  Future<void> mark(int chapter, int action) async {
    final today = studyDay(clock());
    final routine = values('routine')
      ..removeWhere((s) => !s.startsWith('$today|'));
    routine.add('$today|$chapter|$action');
    await prefs.setStringList('seerah.routine', routine.toList());
    await _add('studyDays', today);
  }

  bool completed(int chapter, int action) =>
      values('routine').contains('${studyDay(clock())}|$chapter|$action');
  int get week {
    final days = values('studyDays'), now = studyDate(clock());
    return List.generate(
      7,
      (i) => studyDay(now.subtract(Duration(days: i))),
    ).where(days.contains).length;
  }

  Future<void> finish(int id) async {
    if (review(id) == null) {
      await prefs.setStringList(
        'seerah.review.$id',
        RecallPlan(studyDate(clock()), 0, 'read').encode(),
      );
    }
    await _add('read', '$id');
    await mark(id, 0);
  }

  Future<void> rate(int id, bool remembered) async {
    final now = clock();
    final old = review(id) ?? RecallPlan(studyDate(now), 0, 'read');
    await prefs.setStringList(
      'seerah.review.$id',
      old.answer(now, remembered).encode(),
    );
    if (remembered) await _add('quiz', '$id');
    await mark(id, 4);
  }
}
