import 'package:shared_preferences/shared_preferences.dart';

/// One versioned record per local date. Legacy labels are compatibility mirrors
/// only and cannot change the meaning of an existing record.
class DailyChecklist {
  static const _prayers = {
    'fajr': 'Fajr',
    'dhuhr': 'Dhuhr',
    'asr': 'Asr',
    'maghrib': 'Maghrib',
    'isha': 'Isha',
  };
  static const ids = [
    'fajr',
    'dhuhr',
    'asr',
    'maghrib',
    'isha',
    'taraweeh',
    'dhikr',
  ];
  static String _key(String day) => 'checklist.v1.$day';
  static String _legacy(String id, int pages) => switch (id) {
    'dhikr' => 'task_Morning/Evening Dhikr',
    'taraweeh' => 'task_Taraweeh/Tahajjud',
    _ => 'task_${_prayers[id]} + Read $pages Pages',
  };

  static bool checked(SharedPreferences prefs, String day, String id) =>
      prefs.getStringList(_key(day))?.contains(id) ?? false;

  static Future<void> prepare(
    SharedPreferences prefs,
    String day,
    int pages,
  ) async {
    if (prefs.containsKey(_key(day))) return;
    final previous =
        prefs.getString('last_reset_date') ??
        prefs.getString('quran_progress_date');
    final migrated = <String>[
      if (previous == day)
        for (final id in ids)
          if (prefs.get(_legacy(id, pages)) == true) id,
    ];
    if (!await prefs.setStringList(_key(day), migrated)) {
      throw StateError('Checklist migration failed');
    }
  }

  static Future<void> write(
    SharedPreferences prefs,
    String day,
    String id,
    bool value,
    int pages, {
    bool fromSession = false,
  }) async {
    if (id == 'dhikr' && !fromSession) {
      await prefs.remove('adhkar.autoDay');
    }
    if (!ids.contains(id)) throw ArgumentError.value(id);
    if (!prefs.containsKey(_key(day))) await prepare(prefs, day, pages);
    final updated = (prefs.getStringList(_key(day)) ?? []).toSet();
    if (value) {
      updated.add(id);
    } else {
      updated.remove(id);
    }
    if (!await prefs.setStringList(_key(day), updated.toList())) {
      throw StateError('Checklist could not be saved');
    }
    await prefs.setBool(_legacy(id, pages), value);
  }

  static bool sessionDone(SharedPreferences p, String day, int slot) =>
      p.getBool('azkar.$day.$slot.done') == true ||
      p.getString('adhkar.done.$slot') == day;

  // Only reverse a completion created by the automatic roll-up.
  static Future<void> syncSessions(SharedPreferences p, String day) async {
    final both = sessionDone(p, day, 0) && sessionDone(p, day, 1);
    if (checked(p, day, 'dhikr') == both) return;
    if (!both && p.getString('adhkar.autoDay') != day) return;
    await write(
      p,
      day,
      'dhikr',
      both,
      ((p.getInt('quran_rounds_goal') ?? 1) * 604 / 150).ceil(),
      fromSession: true,
    );
    if (both) {
      await p.setString('adhkar.autoDay', day);
    } else {
      await p.remove('adhkar.autoDay');
    }
  }

  static Future<void> mirror(
    SharedPreferences prefs,
    String day,
    int pages,
  ) async {
    for (final id in ids) {
      await prefs.setBool(_legacy(id, pages), checked(prefs, day, id));
    }
  }
}
