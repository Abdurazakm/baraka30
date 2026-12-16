import 'package:shared_preferences/shared_preferences.dart';
import '../features/khatmah/store.dart';
import '../features/khatmah/plan.dart' as model;

/// Adapter for onboarding and the day-by-day schedule.
class Khatmah {
  final SharedPreferences p;
  Khatmah(this.p);
  KhatmahStore get store => KhatmahStore(p);
  int get rounds => (p.getInt('quran_rounds_goal') ?? 1).clamp(1, 30);
  int get days => store.plan.days;
  bool get paused => store.paused;
  bool get active =>
      p.containsKey('plan.start') || p.containsKey(KhatmahStore.key);
  static String date(DateTime d) => model.dayId(d);
  static DateTime civil(DateTime d) => model.civil(d);
  int elapsed(DateTime now) => civil(
    DateTime.parse(p.getString('plan.paused') ?? date(now)),
  ).difference(store.plan.start).inDays.clamp(0, days - 1);
  Set<int> ids(String key) => (p.getStringList(key) ?? [])
      .map(int.tryParse)
      .whereType<int>()
      .where((i) => i > 0 && i <= 604 * rounds)
      .toSet();
  Set<int> get done => store.plan.pages.keys.toSet();
  List<int> excluding(Set<int> skip) => [
    for (var i = store.plan.first; i <= 604 * rounds; i++)
      if (!skip.contains(i)) i,
  ];
  List<int> get baseline => excluding(ids('plan.base'));
  int target(DateTime now) => paused ? 0 : store.plan.on(now).target;
  Future<void> start(
    int duration,
    Set<int> existing, {
    bool replan = false,
  }) async {
    final old = store.plan;
    final records = {
      for (final id in existing)
        if (id >= old.first && id <= 604 * rounds) id: old.pages[id] ?? '',
    };
    await p.setStringList(
      'plan.base',
      replan ? records.keys.map((v) => '$v').toList() : [],
    );
    await p.remove('plan.paused');
    await store.configure(
      old.edit(
        start: DateTime.now(),
        days: duration,
        rounds: rounds,
        pages: records,
      ),
    );
  }

  Future<void> pause(bool value) async {
    final now = DateTime.now();
    if (value && !paused) {
      await p.setString('plan.paused', date(now));
      await store.refresh();
    } else if (!value && paused) {
      final missed = civil(
        now,
      ).difference(civil(DateTime.parse(p.getString('plan.paused')!)));
      await p.remove('plan.paused');
      await store.configure(
        store.plan.edit(start: store.plan.start.add(missed)),
      );
    }
  }

  Future<void> record(int page) async {
    await store.mark(store.plan.idFor(page));
  }

  Future<void> markToday() async {
    final today = date(DateTime.now());
    final history = p.getStringList('reading.days') ?? [];
    if (!history.contains(today)) {
      await p.setStringList('reading.days', [...history, today]);
    }
  }

  int streak(DateTime now) => store.streak(now);
}
