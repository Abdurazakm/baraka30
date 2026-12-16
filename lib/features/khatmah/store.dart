import 'package:adhan/adhan.dart' show CalculationMethod, Coordinates;
import 'insights.dart';
import 'reminder_copy.dart';
import 'dart:io' show Platform;
import '../../services/prayer_schedule.dart';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'plan.dart';
import 'rhythm.dart';
import 'reminders.dart';

/// One writer per preferences instance. Reader views, home and planner all
/// listen to the same committed snapshot, including after an undo.
class KhatmahStore extends ChangeNotifier {
  static const key = 'khatmah.v1';
  static const historyKey = 'khatmah.history.v1';
  static const _timeKey = 'khatmah.minimumSeconds';
  static const readingTimes = [15, 30, 45, 60, 90, 120];
  String get language => prefs.getString('app_language_code') ?? 'en';
  ReminderCopy get copy => ReminderCopy(language);
  bool get adaptive => prefs.getBool('reading.adaptive') ?? false;
  bool get confirm => prefs.getBool('reading.confirm') ?? false;
  int? _learnedFloor;
  int get minimumSeconds {
    if (!adaptive) return selectedSeconds;
    return _learnedFloor ??= _personalizedTime();
  }

  int _personalizedTime() {
    final info = Insights(
      plan,
      archives,
      DateTime.now(),
      minimum: selectedSeconds,
    );
    if (!info.learned) return selectedSeconds;
    return (info.pace ~/ 2).clamp(selectedSeconds, 120);
  }

  Future<void> verification({bool? learn, bool? requireTap}) async {
    if (learn != null && !await prefs.setBool('reading.adaptive', learn)) {
      throw StateError('Settings');
    }
    if (requireTap != null &&
        !await prefs.setBool('reading.confirm', requireTap)) {
      throw StateError('Settings');
    }
    generation++;
    _learnedFloor = null;
    notifyListeners();
  }

  int get selectedSeconds {
    final saved = prefs.getInt(_timeKey);
    return saved != null && readingTimes.contains(saved) ? saved : 30;
  }

  Future<void> setMinimumSeconds(int seconds) async {
    if (!readingTimes.contains(seconds)) throw ArgumentError.value(seconds);
    if (!await prefs.setInt(_timeKey, seconds)) {
      throw StateError('Could not save reading time');
    }
    _learnedFloor = null;
    generation++;
    notifyListeners();
  }

  static final _instances = Expando<KhatmahStore>();
  factory KhatmahStore(SharedPreferences prefs) =>
      _instances[prefs] ??= KhatmahStore._(prefs);
  KhatmahStore._(this.prefs) : calendar = PrayerCalendar(prefs) {
    final raw = prefs.getString(key);
    plan = raw == null
        ? _import(DateTime.now())
        : KhatmahPlan.fromJson(jsonDecode(raw)['plan']);
    archives = [
      for (final item in prefs.getStringList(historyKey) ?? <String>[])
        KhatmahPlan.fromJson(jsonDecode(item)),
    ];
  }
  final SharedPreferences prefs;
  final PrayerCalendar calendar;
  late KhatmahPlan plan;
  int generation = 0;
  late List<KhatmahPlan> archives;
  bool remindersUnavailable = false;
  Map? _scheduled;
  Map? _events;
  ({DateTime at, String title, String body})? nextAlert(DateTime now) {
    if (paused || remindersUnavailable) return null;
    final raw = prefs.getString(key);
    if (raw == null) return null;
    final events = _events ??= jsonDecode(raw)['events'] as Map?;
    if (events == null) return null;
    for (final e in events.entries) {
      final date = DateTime.parse(e.key);
      if (civil(date).isBefore(civil(now))) continue;
      final rows = (e.value as List).cast<Map>().toList()
        ..sort(
          (a, b) => reminderTime(date, a).compareTo(reminderTime(date, b)),
        );
      for (final row in rows) {
        if (!kIsWeb &&
            Platform.isAndroid &&
            _scheduled?['key'] != '${e.key}/${row["slot"]}') {
          continue;
        }
        final at = _scheduled == null
            ? reminderTime(date, row)
            : DateTime.fromMillisecondsSinceEpoch(_scheduled!['at']);
        if (at.isAfter(now)) {
          return (
            at: at,
            title: row['title'] as String,
            body: row['body'] as String,
          );
        }
      }
    }
    return null;
  }

  bool get paused => prefs.containsKey('plan.paused');
  List<int?> get delays => [
    for (final name in prayerKeys) prefs.getInt('worship.$name'),
  ];
  int streak(DateTime now) => plan.streak(now, {
    ...?prefs.getStringList('reading.days'),
    for (final a in archives) ...a.log.keys,
  });
  KhatmahPlan _import(DateTime now) {
    final today = dayId(now);
    final rounds = (prefs.getInt('quran_rounds_goal') ?? 1).clamp(1, 30);
    final pages = <int, String>{};
    void add(String key, String date) {
      for (final s in prefs.getStringList(key) ?? <String>[]) {
        final id = int.tryParse(s);
        if (id != null && id >= 1 && id <= rounds * 604) pages[id] = date;
      }
    }

    if (prefs.getString('quran_progress_month') == today.substring(0, 7)) {
      add('quran_pages_read_month', '');
    }
    if (prefs.getString('quran_progress_date') == today) {
      add('quran_pages_read_today', today);
    }
    if (prefs.containsKey('plan.start')) {
      final dates = {...pages};
      pages.clear();
      add('plan.pages', '');
      for (final id in pages.keys.toList()) {
        if (dates[id] == today) pages[id] = today;
      }
    }
    final days = (prefs.getInt('schedule.days') ?? 30).clamp(1, 604);
    if (!prefs.containsKey('plan.start')) {
      for (int i = 0; i < days; i++) {
        if (prefs.getBool('schedule.$rounds.$days.${i + 1}') != true) continue;
        int before(int n) =>
            604 * rounds ~/ days * n + n.clamp(0, 604 * rounds % days);
        for (int j = before(i) + 1; j <= before(i + 1); j++) {
          pages[j] ??= '';
        }
      }
    }
    return KhatmahPlan(
      start: DateTime.tryParse(prefs.getString('plan.start') ?? '') ?? now,
      days: days,
      rounds: rounds,
      pages: pages,
      afterPrayer: delays.any((d) => d != null),
    );
  }

  Future<void> _tail = Future.value();
  Future<bool> _queue(Future<bool> Function() action) {
    final job = _tail.then((_) => action());
    _tail = job.then<void>((_) {}, onError: (Object _) {});
    return job;
  }

  Future<bool> mark(
    int id, {
    bool through = false,
    bool undo = false,
    DateTime? at,
  }) {
    final when = at ?? DateTime.now();
    return _queue(() async {
      if (paused) return false;
      final updated = plan.mark(id, when, through: through, undo: undo);
      if (identical(updated, plan)) return false;
      await _commit(updated);
      return true;
    });
  }

  /// Auto-credit is always for one exact ID in the same round and plan
  /// that were on screen. Recheck after any earlier queued edits.
  Future<bool> creditVisit(
    int id,
    int viewed,
    int seconds, {
    int? folio,
    bool confirmed = false,
  }) {
    final when = DateTime.now();
    return _queue(() async {
      if (paused ||
          (confirm && !confirmed) ||
          minimumSeconds != seconds ||
          viewed != generation ||
          id != plan.idFor(KhatmahPlan.number(id))) {
        return false;
      }
      final updated = folio == null
          ? plan.mark(id, when)
          : plan.finishFolio(folio, when);
      if (identical(updated, plan)) return false;
      final key = '${dayId(when)}/read/${when.hour ~/ 4}';
      await _commit(
        updated.edit(
          activity: {
            ...plan.activity,
            key: ((plan.activity[key] ?? 0) + seconds).clamp(0, 86400),
          },
        ),
      );
      return true;
    });
  }

  Future<bool> configure(KhatmahPlan next, {bool restart = false}) =>
      _queue(() async {
        final old = plan;
        generation++;
        if (restart) {
          final previous = prefs.getStringList(historyKey) ?? <String>[];
          final entry = jsonEncode(old.toJson());
          if (previous.lastOrNull != entry &&
              !await prefs.setStringList(historyKey, [...previous, entry])) {
            throw StateError('Could not archive plan');
          }
        }
        if (restart) await prefs.remove('plan.paused');
        if (plan.afterPrayer != next.afterPrayer) {
          for (final name in prayerKeys) {
            if (next.afterPrayer) {
              await prefs.setInt('worship.$name', 15);
            } else {
              await prefs.remove('worship.$name');
            }
          }
        }
        await _commit(next);
        await prefs.setString('plan.start', dayId(next.start));
        await prefs.setInt('schedule.days', next.days);
        if (restart) {
          archives = [...archives, old];
          _learnedFloor = null;
        }
        await prefs.setInt('quran_rounds_goal', next.rounds);
        notifyListeners();
        return true;
      });

  Future<bool> setPages(Iterable<int> ids, bool read) => _queue(() async {
    if (paused) return false;
    final records = {...plan.pages};
    final date = dayId(DateTime.now());
    for (final id in ids) {
      if (id < plan.first || id > plan.end) continue;
      if (read) {
        records[id] ??= date;
      } else {
        records.remove(id);
      }
    }
    await _commit(plan.withPages(records));
    return true;
  });
  ReminderPreferences get preferences => ReminderPreferences.fromJson(
    jsonDecode(prefs.getString('reading.alerts.v1') ?? '{}'),
  );
  Future<void> changeAlerts(ReminderPreferences value) async {
    if (!await prefs.setString(
      'reading.alerts.v1',
      jsonEncode(value.toJson()),
    )) {
      throw StateError('Settings');
    }
    await _queue(() async {
      await _commit(plan);
      return true;
    });
  }

  Future<bool> progressAt(int id, String? reference) => _queue(() async {
    if (id < plan.first || id > plan.end || plan.pages.containsKey(id)) {
      return false;
    }
    final items = {...plan.partial}..remove(id);
    if (reference != null) items[id] = reference;
    await _commit(plan.edit(partial: items));
    return true;
  });

  Future<bool> logTime(
    int id,
    DateTime when,
    int seconds,
    String type, {
    int? duration,
    int? session,
  }) => _queue(() async {
    if (session != null && session != generation) return false;
    if (seconds < 1 || !const ['read', 'revision', 'paper'].contains(type)) {
      return false;
    }
    final key = '${dayId(when)}/$type/${when.hour ~/ 4}';
    final count = ((plan.activity[key] ?? 0) + seconds).clamp(0, 86400);
    final samples = {...plan.times};
    if (duration != null &&
        plan.pages.containsKey(id) &&
        duration >= minimumSeconds &&
        duration <= 600) {
      samples[id] = duration;
    }
    await _commit(
      plan.edit(activity: {...plan.activity, key: count}, times: samples),
    );
    return true;
  });

  Future<bool> syncDelays() => _queue(() async {
    await _commit(plan.edit(afterPrayer: delays.any((d) => d != null)));
    return true;
  });
  Future<bool> reloadAfterRestore() => _queue(() async {
    generation++;
    final saved = KhatmahStore._(prefs);
    archives = saved.archives;
    // Restoring reading data does not change device reminder consent.
    await _commit(
      saved.plan.edit(
        afterPrayer: delays.any((d) => d != null),
        evening: plan.evening,
        clearEvening: plan.evening == null,
      ),
    );
    return true;
  });

  Future<bool> refresh() => _queue(() async {
    if (!prefs.containsKey(key) ||
        !prefs.getString(key)!.contains('"widget"') ||
        preferences.hasSchedule ||
        plan.afterPrayer ||
        plan.evening != null ||
        remindersUnavailable) {
      await _commit(plan);
    } else {
      notifyListeners();
    }
    return true;
  });

  Future<void> _commit(KhatmahPlan updated) async {
    final settings = preferences;
    final enabled =
        updated.afterPrayer || updated.evening != null || settings.hasSchedule;
    final now = DateTime.now();
    final date = dayId(now);
    if (!paused && updated.log.containsKey(date)) {
      final target = updated.on(now).target;
      if (updated.targets[date] != target) {
        updated = updated.edit(targets: {...updated.targets, date: target});
      }
    }
    final job = _Projection(
      updated,
      now,
      paused,
      language,
      settings,
      delays,
      selectedPlace(prefs),
      prayerMethod(prefs),
      prefs.getBool('prayer.hanafi') ?? false,
    );
    final background =
        !kIsWeb &&
        Platform.isAndroid &&
        (updated.days > 45 || updated.pages.length > 500 || updated.rounds > 3);
    final (data, events) = background
        ? await compute(_project, job, debugLabel: 'Khatmah reminders')
        : job.encode(calendar.times);
    if (!await prefs.setString(key, data)) {
      throw StateError('Could not save Khatmah');
    }
    _events = events;
    plan = updated;
    _learnedFloor = null;
    if (!kIsWeb && Platform.isAndroid) {
      try {
        final allowed = await khatmahChannel.invokeMethod<bool>('sync');
        remindersUnavailable = enabled && allowed != true;
        _scheduled = await khatmahChannel.invokeMapMethod<String, dynamic>(
          'scheduled',
        );
      } catch (_) {
        remindersUnavailable = enabled;
      }
    }
    notifyListeners();
  }
}

// Send only immutable plan inputs to a worker. Preferences and UI listeners
// remain on the main isolate. Short plans reuse the prayer calendar cache.
class _Projection {
  const _Projection(
    this.plan,
    this.now,
    this.paused,
    this.language,
    this.settings,
    this.delays,
    this.place,
    this.method,
    this.hanafi,
  );
  final KhatmahPlan plan;
  final DateTime now;
  final bool paused, hanafi;
  final String language;
  final ReminderPreferences settings;
  final List<int?> delays;
  final Coordinates? place;
  final CalculationMethod method;

  List<DateTime> times(DateTime date) {
    if (place == null) return const [];
    final t = calculate(place!, date, hanafi, method: method);
    return t == null ? const [] : schedule(t).values.toList();
  }

  (String, Map) encode(List<DateTime> Function(DateTime) calendar) {
    final copy = ReminderCopy(language);
    final events = paused
        ? const <String, dynamic>{}
        : reminders(
            plan,
            now,
            calendar,
            delays: delays,
            preferences: settings,
            language: language,
          );
    return (
      jsonEncode({
        'plan': plan.toJson(),
        'events': events,
        'quiet': settings.toJson(),
        'minutesLabel': copy('min'),
        'channelLabel': copy('Reading reminders'),
        'widget': widgetProjection(
          plan,
          now,
          paused: paused,
          am: language == 'am',
        ),
      }),
      events,
    );
  }
}

(String, Map) _project(_Projection job) => job.encode(job.times);
