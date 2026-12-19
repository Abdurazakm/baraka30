import '../features/khatmah/plan.dart';
import '../features/khatmah/store.dart';
import '../features/library/record.dart';
import '../features/streak/archive.dart';
import 'seerah_progress.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Opt-in backup excludes device settings, credentials, coordinates and downloads.
class ReadingArchive {
  static const pending = 'reading.restore.v1';
  static const lists = {
    'study.saved',
    'review.queue',
    'quran_highlighted_verses',
    'adhkar.saved',
  };
  static final _ref = RegExp(r'^[1-9]\d{0,2}:[1-9]\d{0,2}$');
  static const pageLists = {
    'plan.pages',
    'plan.base',
    'quran_pages_read_today',
    'quran_pages_read_month',
  };
  static const dates = {'quran_progress_date', 'plan.start', 'plan.paused'};
  static const marks = {
    'reading.days',
    'seerah.saved',
    'seerah.episodes',
    'seerah.stars',
    'seerah.read',
    'seerah.quiz',
    'seerah.days',
    'seerah.studyDays',
    'seerah.lessons',
    'seerah.highlights',
    'hadith.saved',
  };
  static final journal = RegExp(r'^journal\.\d{4}-\d\d-\d\d$');
  static final seerahRecord = RegExp(
    r'^seerah\.(note|review)\.([0-9]|[12][0-9]|3[0-5])$',
  );
  static final reflection = RegExp(r'^reflection\.\d{10,18}$');
  static final ledger = RegExp(
    r'^local\.v1\.(SAR|ETB|household|circle\.[123])\.\d{4}-(0[1-9]|1[0-2])(\.goal)?$',
  );
  static final group = RegExp(r'^circle\.(goal|done)\.[0-3]$');
  static final legacy = RegExp(r'^schedule\.\d{1,3}\.\d{1,3}\.\d{1,3}$');
  static bool _day(String v) =>
      v.length == 10 &&
      DateTime.tryParse(v)?.toIso8601String().split('T').first == v;
  // Re-encode only the plan, never import native scheduled events.
  static String _plan(Object? raw, {required bool active}) {
    try {
      final decoded = jsonDecode(raw as String);
      final plan = KhatmahPlan.fromJson(
        active ? decoded['plan'] : decoded,
      ).edit(afterPrayer: false, clearEvening: true);
      if (plan.start.year < 1900 ||
          plan.start.year > 2200 ||
          !plan.pages.values.every((s) => s.isEmpty || _day(s))) {
        throw const FormatException();
      }
      return jsonEncode(
        active ? {'plan': plan.toJson(), 'events': {}} : plan.toJson(),
      );
    } catch (_) {
      throw const FormatException('Invalid reading plan');
    }
  }

  static const _sectionPrefix = 'study.sections.';
  static final _section = RegExp(
    r'^(save|mark)\.(meaning|revelation|tafsir|scholars|hadith|related|lessons)$',
  );
  static bool _extra(String k) =>
      (k.startsWith(_sectionPrefix) &&
          _ref.hasMatch(k.substring(_sectionPrefix.length))) ||
      k == KhatmahStore.key ||
      k == KhatmahStore.historyKey ||
      pageLists.contains(k) ||
      dates.contains(k) ||
      marks.contains(k) ||
      seerahRecord.hasMatch(k) ||
      k == 'seerah.group' ||
      journal.hasMatch(k) ||
      reflection.hasMatch(k) ||
      ledger.hasMatch(k) ||
      group.hasMatch(k) ||
      legacy.hasMatch(k) ||
      StreakArchive.owns(k) ||
      LibraryArchive.owns(k) ||
      const {
        'quran_progress_month',
        'quran_current_page',
        'schedule.days',
        'quran_rounds_goal',
        'seerah.last',
        'seerah.episode',
        'seerah.pace',
      }.contains(k);

  /// Records that keep their own history are merged by their own rules.
  static String? _combine(
    String key,
    Object? local,
    Object? incoming, {
    required bool replace,
  }) => StreakArchive.owns(key)
      ? StreakArchive.combine(key, local, incoming as String, replace: replace)
      : LibraryArchive.owns(key)
      ? LibraryArchive.combine(key, local, incoming as String, replace: replace)
      : null;

  static bool _valid(String k, Object? v, Set<String> refs) {
    if (StreakArchive.owns(k)) return StreakArchive.valid(k, v);
    if (LibraryArchive.owns(k)) return LibraryArchive.valid(k, v);
    if (k.startsWith('seerah.note.')) return v is String && v.length <= 8000;
    if (legacy.hasMatch(k)) return v is bool;
    if (dates.contains(k)) return v is String && _day(v);
    if (k == 'quran_progress_month') return v is String && _day('$v-01');
    if (k == 'quran_rounds_goal') return v is int && v > 0 && v <= 30;
    if (k == 'seerah.episode') return v is int && v >= 0 && v < 108;
    if (k == 'seerah.pace') return v is int && const {1, 6, 9}.contains(v);
    if (k == 'seerah.last') return v is int && v >= 0 && v < 10000;
    if (k == 'schedule.days' || k == 'quran_current_page') {
      return v is int && v >= 1 && v <= 604;
    }
    if (ledger.hasMatch(k) && k.endsWith('.goal')) {
      return v is int && v > 0 && v < 10000000000;
    }
    if (v is! List ||
        v.length > 50000 ||
        !v.every((x) => x is String && x.length <= 10000)) {
      return false;
    }
    final a = v.cast<String>();
    if (k.startsWith(_sectionPrefix)) {
      return refs.contains(k.substring(_sectionPrefix.length)) &&
          a.isNotEmpty &&
          a.length <= 14 &&
          a.toSet().length == a.length &&
          a.every(_section.hasMatch);
    }
    if (k == 'seerah.episodes' || k == 'seerah.stars') {
      return a.length <= 108 &&
          a.toSet().length == a.length &&
          a.every((s) {
            final id = int.tryParse(s);
            return id != null && id >= 0 && id < 108 && s == id.toString();
          });
    }
    if (k.startsWith('seerah.review.')) return RecallPlan.parse(a) != null;
    if (k == 'seerah.studyDays') return a.every(_day);
    if (k == 'seerah.group') {
      if (a.length < 3 || a.length > 14) return false;
      final start = int.tryParse(a[0]), end = int.tryParse(a[1]);
      return start != null &&
          end != null &&
          start >= 0 &&
          start <= end &&
          end < 36 &&
          a.skip(2).every((s) {
            final parts = s.split('|');
            return parts.length == 2 &&
                parts.first.trim().isNotEmpty &&
                parts.first.length <= 40 &&
                RegExp(r'^[01]{36}$').hasMatch(parts.last);
          });
    }
    bool number(String x, int max) =>
        int.tryParse(x) != null && int.parse(x) > 0 && int.parse(x) <= max;
    bool hadith(String x) =>
        RegExp(r'^[0-3]:[1-9]\d{0,3}$').hasMatch(x) &&
        int.parse(x.substring(2)) <= [7277, 7459, 1896, 42][int.parse(x[0])];
    if (pageLists.contains(k)) return a.every((x) => number(x, 18120));
    if (k == 'reading.days' || k == 'seerah.days') return a.every(_day);
    if (k == 'hadith.saved') return a.every(hadith);
    if (k.startsWith('seerah.')) {
      return a.every(RegExp(r'^\d{1,4}(:\d{1,4})?$').hasMatch);
    }
    if (journal.hasMatch(k)) {
      return _day(k.substring(8)) &&
          a.every(
            const {
              'fajr',
              'dhuhr',
              'asr',
              'maghrib',
              'isha',
              'fast',
              'charity',
              'lesson',
              'dua',
              'paused',
              'voluntary',
              'makeup',
            }.contains,
          );
    }
    if (reflection.hasMatch(k)) {
      return a.length == 5 &&
          _day(a[0]) &&
          (a[3].isEmpty || refs.contains(a[3])) &&
          (a[4].isEmpty || hadith(a[4]));
    }
    if (k.startsWith('circle.goal.')) {
      return a.length >= 2 &&
          a.length <= 31 &&
          (a.first == '0' || number(a.first, 114)) &&
          a.skip(1).every((x) => x.isNotEmpty && x.length <= 60);
    }
    if (k.startsWith('circle.done.')) return a.every((x) => number(x, 604));
    if (ledger.hasMatch(k)) {
      return a.every(
        (x) =>
            _day(x.split('|').first) &&
            RegExp(
              r'^\d{4}-\d\d-\d\d\|((Sadaqah|Zakat|Service)\|[^|]{0,160}\|)?\d{1,10}$',
            ).hasMatch(x),
      );
    }
    return false;
  }

  static bool _allowed(String k) =>
      _extra(k) ||
      lists.contains(k) ||
      k == 'quran_bookmark' ||
      (k.startsWith('note.') && _ref.hasMatch(k.substring(5)));

  /// Library and streak records that are damaged on this device. One of them
  /// would make the whole backup unreadable, so they are left out of it.
  static Set<String> unreadable(SharedPreferences prefs) => {
    for (final k in prefs.getKeys())
      if (StreakArchive.owns(k) && !StreakArchive.valid(k, prefs.get(k)) ||
          LibraryArchive.owns(k) && !LibraryArchive.valid(k, prefs.get(k)))
        k,
  };
  static Map<String, Object> snapshot(SharedPreferences prefs) => {
    for (final k in prefs.getKeys().difference(unreadable(prefs)))
      if (_allowed(k) && prefs.get(k) != null)
        k: k == KhatmahStore.key
            ? _plan(prefs.get(k), active: true)
            : prefs.get(k)!,
  };
  static String encode(Map<String, Object> records) =>
      jsonEncode({'format': 'baraka30-reading-2', 'records': records});
  static Map<String, Object> parse(
    String text,
    Set<String> refs,
    Set<String> adhkar,
  ) {
    final raw = jsonDecode(text);
    if (raw is! Map ||
        !const {
          'baraka30-reading-1',
          'baraka30-reading-2',
        }.contains(raw['format']) ||
        raw['records'] is! Map) {
      throw const FormatException();
    }
    final out = <String, Object>{};
    for (final e in (raw['records'] as Map).entries) {
      final k = e.key as String;
      final v = e.value;
      if (!_allowed(k)) throw const FormatException();
      if (k == KhatmahStore.key) {
        out[k] = _plan(v, active: true);
      } else if (k == KhatmahStore.historyKey) {
        if (v is! List) throw const FormatException();
        out[k] = v.map<String>((entry) => _plan(entry, active: false)).toList();
      } else if (_extra(k)) {
        if (!_valid(k, v, refs)) throw const FormatException();
        out[k] = v is List ? v.cast<String>().toList() : v as Object;
      } else if (lists.contains(k)) {
        final valid = k == 'adhkar.saved' ? adhkar : refs;
        if (v is! List ||
            v.length > valid.length ||
            !v.every((r) => r is String && valid.contains(r))) {
          throw const FormatException();
        }
        out[k] = v.cast<String>().toSet().toList();
      } else if (k == 'quran_bookmark' && v is int && v >= 1 && v <= 604) {
        out[k] = v;
      } else if (k.startsWith('note.') &&
          refs.contains(k.substring(5)) &&
          v is String &&
          v.length <= 8000) {
        out[k] = v;
      } else {
        throw const FormatException();
      }
    }
    if (out.containsKey(KhatmahStore.key)) {
      final plan = KhatmahPlan.fromJson(
        jsonDecode(out[KhatmahStore.key] as String)['plan'],
      );
      out['quran_rounds_goal'] = plan.rounds;
      out['schedule.days'] = plan.days;
      out['plan.start'] = dayId(plan.start);
    }
    return out;
  }

  static Map<String, Object> additions(
    Map<String, Object> local,
    Map<String, Object> incoming,
  ) {
    final result = <String, Object>{};
    for (final e in incoming.entries) {
      if (lists.contains(e.key) ||
          marks.contains(e.key) ||
          e.key.startsWith(_sectionPrefix)) {
        final old = local[e.key] as List<String>? ?? [];
        final merged = {...old, ...e.value as List<String>};
        if (merged.length > old.length) result[e.key] = merged.toList();
      } else if (_combine(e.key, local[e.key], e.value, replace: false)
          case final merged?) {
        if (merged != local[e.key]) result[e.key] = merged;
      } else if (!local.containsKey(e.key)) {
        result[e.key] = e.value;
      }
    }
    return result;
  }

  static Future<void> _apply(
    SharedPreferences p,
    Map<String, Object> records,
  ) async {
    for (final e in records.entries) {
      if (!_allowed(e.key)) throw const FormatException();
      final ok = switch (e.value) {
        bool v => await p.setBool(e.key, v),
        int v => await p.setInt(e.key, v),
        String v => await p.setString(e.key, v),
        List v => await p.setStringList(e.key, v.cast<String>()),
        _ => false,
      };
      if (!ok) throw StateError('Write failed');
    }
  }

  static Future<void> recover(SharedPreferences p) async {
    final log = p.getString(pending);
    if (log == null) return;
    final old = (jsonDecode(log) as Map).cast<String, dynamic>();
    for (final e in old.entries) {
      if (!_allowed(e.key)) throw const FormatException();
      if (e.value == null) {
        if (!await p.remove(e.key)) throw StateError('Rollback failed');
      } else {
        await _apply(p, {e.key: e.value as Object});
      }
    }
    if (!await p.remove(pending)) throw StateError('Rollback failed');
  }

  static Future<void> merge(
    SharedPreferences p,
    Map<String, Object> incoming, {
    bool replace = false,
  }) async {
    if (p.containsKey(pending)) throw StateError('Recovery pending');
    final records = replace
        ? {
            for (final e in incoming.entries)
              e.key:
                  _combine(e.key, p.get(e.key), e.value, replace: true) ??
                  e.value,
          }
        : additions(snapshot(p), incoming);
    if (records.isEmpty) return;
    final clear =
        replace &&
            (incoming.containsKey(KhatmahStore.key) ||
                incoming.containsKey("plan.start"))
        ? {
            KhatmahStore.key,
            'plan.paused',
            'plan.start',
            'plan.base',
            'plan.pages',
          }.difference(records.keys.toSet())
        : <String>{};
    final before = {
      for (final key in [...records.keys, ...clear]) key: p.get(key),
    };
    if (!await p.setString(pending, jsonEncode(before))) {
      throw StateError('Unable to stage');
    }
    try {
      for (final k in clear) {
        if (!await p.remove(k)) throw StateError('Unable to restore plan');
      }
      await _apply(p, records);
      if (!await p.remove(pending)) throw StateError('Unable to commit');
    } catch (_) {
      await recover(p);
      rethrow;
    }
  }
}
