import 'dart:convert';

import 'package:flutter/material.dart';

import '../khatmah/plan.dart' show civil, dayId;

/// Stable names. They are stored with each completion, so never rename one.
enum StreakActivity {
  quran('Quran reading', Icons.menu_book_outlined),
  listening('Quran listening', Icons.headphones_outlined),
  morning('Morning Adhkar', Icons.wb_sunny_outlined),
  evening('Evening Adhkar', Icons.nights_stay_outlined),
  tasbih('Tasbih', Icons.fingerprint_rounded),
  salah('Salah', Icons.mosque_outlined),
  hadith('Hadith', Icons.library_books_outlined),
  tafsir('Tafsir', Icons.auto_stories_outlined),
  seerah('Seerah', Icons.history_edu_outlined),
  essentials('Islamic Essentials', Icons.school_outlined),
  sahaba('Stories of the Sahaba', Icons.groups_outlined),
  prophets('Stories of the Prophets', Icons.route_outlined),
  night('Salatul Layl', Icons.dark_mode_outlined);

  const StreakActivity(this.label, this.icon);

  /// English source text, localized where it is displayed.
  final String label;
  final IconData icon;

  static StreakActivity? of(String name) =>
      values.where((a) => a.name == name).firstOrNull;
}

/// Five minutes of actual playback during one local day.
const streakListeningSeconds = 300;

final _reference = RegExp(r'^[A-Za-z0-9][A-Za-z0-9:._|-]{0,79}$');
bool streakReference(String value) => _reference.hasMatch(value);

/// A short, stable reference for a name that was not written as one.
String streakSafeReference(String value) {
  if (streakReference(value)) return value;
  var hash = 0x811c9dc5;
  for (final unit in value.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return 'ref-${hash.toRadixString(16).padLeft(8, '0')}';
}

bool streakDate(String value) =>
    value.length == 10 &&
    RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(value) &&
    DateTime.tryParse(
          '${value}T00:00:00Z',
        )?.toIso8601String().startsWith(value) ==
        true;

/// What was completed on one local calendar date. A date is active when it
/// holds at least one completion, however many activities it lists.
class StreakDay {
  const StreakDay({this.done = const {}, this.listened = 0});
  final Map<StreakActivity, Set<String>> done;
  final int listened;

  bool get active => done.values.any((refs) => refs.isNotEmpty);
  bool get isEmpty => !active && listened == 0;
  Iterable<StreakActivity> get activities => [
    for (final a in StreakActivity.values)
      if (done[a]?.isNotEmpty ?? false) a,
  ];
  Set<String> refs(StreakActivity a) => done[a] ?? const {};

  StreakDay replace(StreakActivity activity, Set<String> refs) => StreakDay(
    done: {
      for (final e in done.entries)
        if (e.key != activity) e.key: e.value,
      if (refs.isNotEmpty) activity: Set.unmodifiable(refs),
    },
    listened: listened,
  );
  StreakDay withListening(int seconds) =>
      StreakDay(done: done, listened: seconds.clamp(0, 86400));

  /// Keep both histories when a backup overlaps this device.
  StreakDay merge(StreakDay other) => StreakDay(
    done: {
      for (final a in StreakActivity.values)
        if ({...refs(a), ...other.refs(a)} case final all when all.isNotEmpty)
          a: all,
    },
    listened: listened > other.listened ? listened : other.listened,
  );

  Map<String, Object> toJson() => {
    if (listened > 0) 'listened': listened,
    'done': {for (final a in activities) a.name: refs(a).toList()..sort()},
  };
}

/// One versioned document per month keeps each save small.
class StreakMonth {
  const StreakMonth(this.days);
  static const version = 1;
  static const prefix = 'streak.v1.';
  static final keyPattern = RegExp(r'^streak\.v1\.\d{4}-(0[1-9]|1[0-2])$');
  static String keyFor(String date) => '$prefix${date.substring(0, 7)}';

  final Map<String, StreakDay> days;

  StreakMonth put(String date, StreakDay day) => StreakMonth({
    for (final e in days.entries)
      if (e.key != date) e.key: e.value,
    if (!day.isEmpty) date: day,
  });

  StreakMonth merge(StreakMonth other) => StreakMonth({
    for (final date in {...days.keys, ...other.days.keys})
      date: (days[date] ?? const StreakDay()).merge(
        other.days[date] ?? const StreakDay(),
      ),
  });

  String encode() => jsonEncode({
    'version': version,
    'days': {
      for (final date in days.keys.toList()..sort()) date: days[date]!.toJson(),
    },
  });

  /// Reject anything unexpected. A damaged month must never be replaced by a
  /// blank one, and a backup must not introduce unknown records.
  factory StreakMonth.decode(String raw, String month) {
    final data = jsonDecode(raw);
    if (data is! Map || data['version'] != version || data['days'] is! Map) {
      throw const FormatException('Unknown streak record');
    }
    final days = <String, StreakDay>{};
    for (final entry in (data['days'] as Map).entries) {
      final date = entry.key;
      final value = entry.value;
      if (date is! String ||
          !streakDate(date) ||
          !date.startsWith('$month-') ||
          value is! Map ||
          value['done'] is! Map) {
        throw const FormatException('Invalid streak date');
      }
      final listened = value['listened'] ?? 0;
      if (listened is! int || listened < 0 || listened > 86400) {
        throw const FormatException('Invalid listening time');
      }
      final done = <StreakActivity, Set<String>>{};
      for (final item in (value['done'] as Map).entries) {
        final activity = StreakActivity.of('${item.key}');
        final refs = item.value;
        if (activity == null ||
            refs is! List ||
            refs.isEmpty ||
            refs.length > 2000 ||
            !refs.every((r) => r is String && streakReference(r))) {
          throw const FormatException('Invalid streak activity');
        }
        done[activity] = refs.cast<String>().toSet();
      }
      days[date] = StreakDay(done: done, listened: listened);
    }
    return StreakMonth(days);
  }
}

/// A setting with the date it changed, so a later change never rewrites what
/// was in effect on an earlier missed day.
class DatedSetting {
  const DatedSetting(this.initial, [this.changes = const []]);
  final bool initial;
  final List<(String, bool)> changes;

  bool on(String date) {
    var value = initial;
    for (final (from, next) in changes) {
      if (from.compareTo(date) > 0) break;
      value = next;
    }
    return value;
  }

  /// Whether the setting was on for any part of [date]. Turning it off in the
  /// evening and on again after midnight leaves no whole day without it.
  bool within(String date) => on(date) || on(streakDayAfter(date, -1));

  DatedSetting set(String date, bool value) {
    final kept = [
      for (final change in changes)
        if (change.$1.compareTo(date) < 0) change,
    ];
    final before = kept.isEmpty ? initial : kept.last.$2;
    return DatedSetting(initial, [...kept, if (before != value) (date, value)]);
  }

  /// Combine two devices. This device wins on dates both have changed.
  DatedSetting merge(DatedSetting other) {
    final all = {
      for (final c in other.changes) c.$1: c.$2,
      for (final c in changes) c.$1: c.$2,
    };
    final dates = all.keys.toList()..sort();
    return DatedSetting(initial, [for (final d in dates) (d, all[d]!)]);
  }

  List<Object> toJson() => [
    for (final (date, value) in changes) [date, value],
  ];
  factory DatedSetting.fromJson(Object? raw, bool initial) {
    if (raw == null) return DatedSetting(initial);
    if (raw is! List || raw.length > 5000) throw const FormatException();
    String? last;
    return DatedSetting(initial, [
      for (final row in raw)
        if (row is List &&
            row.length == 2 &&
            row[0] is String &&
            streakDate(row[0]) &&
            row[1] is bool &&
            (last == null || (row[0] as String).compareTo(last) > 0))
          (last = row[0] as String, row[1] as bool)
        else
          throw const FormatException('Invalid setting history'),
    ]);
  }
}

enum StreakSlot {
  morning(8 * 60),
  maghrib(20),
  night(21 * 60 + 30);

  const StreakSlot(this.initial);

  /// Minutes after midnight, or minutes after Maghrib for [maghrib].
  final int initial;
  bool valid(int value) => switch (this) {
    morning => value >= 0 && value < 24 * 60,
    maghrib => const [10, 20, 30, 45, 60].contains(value),
    // The local day ends at midnight, so a last reminder belongs before it.
    night => value >= 12 * 60 && value < 24 * 60,
  };
}

class StreakSettings {
  const StreakSettings({
    this.since,
    this.hidden = false,
    this.tracking = const DatedSetting(true),
    this.protection = const DatedSetting(true),
    this.times = const {},
  });
  static const key = 'streak.settings.v1';

  /// The first date Baraka kept these records. Earlier dates are neither
  /// active nor missed.
  final String? since;
  final bool hidden;
  final DatedSetting tracking, protection;
  final Map<StreakSlot, int> times;

  int time(StreakSlot slot) => times[slot] ?? slot.initial;

  StreakSettings copy({
    String? since,
    bool? hidden,
    DatedSetting? tracking,
    DatedSetting? protection,
    Map<StreakSlot, int>? times,
  }) => StreakSettings(
    since: since ?? this.since,
    hidden: hidden ?? this.hidden,
    tracking: tracking ?? this.tracking,
    protection: protection ?? this.protection,
    times: times ?? this.times,
  );

  StreakSettings merge(StreakSettings other) => copy(
    since: switch ((since, other.since)) {
      (null, final b) => b,
      (final a, null) => a,
      (final String a, final String b) => a.compareTo(b) < 0 ? a : b,
    },
    tracking: tracking.merge(other.tracking),
    protection: protection.merge(other.protection),
    times: {...other.times, ...times},
  );

  String encode() => jsonEncode({
    'version': 1,
    'since': ?since,
    'hidden': hidden,
    'tracking': tracking.toJson(),
    'protection': protection.toJson(),
    'times': {for (final e in times.entries) e.key.name: e.value},
  });

  factory StreakSettings.decode(String? raw) {
    if (raw == null) return const StreakSettings();
    final data = jsonDecode(raw);
    if (data is! Map || data['version'] != 1) {
      throw const FormatException('Unknown streak settings');
    }
    final since = data['since'];
    final times = data['times'] ?? const {};
    if ((since != null && (since is! String || !streakDate(since))) ||
        data['hidden'] is! bool ||
        times is! Map) {
      throw const FormatException('Invalid streak settings');
    }
    return StreakSettings(
      since: since,
      hidden: data['hidden'],
      tracking: DatedSetting.fromJson(data['tracking'], true),
      protection: DatedSetting.fromJson(data['protection'], true),
      times: {
        for (final e in times.entries) _slot(e.key, e.value): e.value as int,
      },
    );
  }

  static StreakSlot _slot(Object? name, Object? value) {
    final slot = StreakSlot.values.where((s) => s.name == name).firstOrNull;
    if (slot == null || value is! int || !slot.valid(value)) {
      throw const FormatException('Invalid reminder time');
    }
    return slot;
  }
}

DateTime streakCivil(String date) => DateTime.parse('${date}T00:00:00Z');
String streakDayAfter(String date, [int days = 1]) =>
    dayId(civil(streakCivil(date).add(Duration(days: days))));
