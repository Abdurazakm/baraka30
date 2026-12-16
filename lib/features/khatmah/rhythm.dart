import 'dart:math';

enum ReaderProfile {
  beginner('Beginner', 240, 5),
  regular('Regular', 120, 21),
  advanced('Advanced', 75, 41),
  tajweed('Tajweed', 270, 4),
  memory('Memorization', 300, 2),
  busy('Busy days', 120, 8),
  printed('Printed Mushaf', 120, 15);

  const ReaderProfile(this.label, this.seconds, this.suggested);
  final String label;
  final int seconds, suggested;
}

enum Recovery { gentle, freeDays, quick, extend, custom }

/// A date-specific cap changes the opening target, never past page credits.
class Rhythm {
  const Rhythm({
    this.profile = ReaderProfile.regular,
    this.free = 96,
    this.factor = 1,
    this.freeWeights = const [],
    this.limits = const {},
    this.styles = const {},
    this.mode = 'Everyday',
    this.windows = const {},
    this.baseline = 0,
  });
  final ReaderProfile profile;
  final int free, factor, baseline;
  final List<int> freeWeights;
  final Map<String, int> limits;
  final Map<String, List<int>> styles;
  final String mode;
  final Map<String, int> windows;
  bool isFree(DateTime d) => free & (1 << (d.weekday - 1)) != 0;
  List<int> shares(DateTime d, List<int> standard) {
    final special = styles[d.toIso8601String().substring(0, 10)];
    if (special != null) return special;
    return isFree(d) && freeWeights.isNotEmpty ? freeWeights : standard;
  }

  int units(DateTime d) => isFree(d) ? factor : 1;
  int totalUnits(DateTime from, int days) {
    int total = 0;
    for (int i = 0; i < 7; i++) {
      total +=
          units(from.add(Duration(days: i))) *
          (days ~/ 7 + (i < days % 7 ? 1 : 0));
    }
    return total;
  }

  int target(DateTime day, int opening, int days) {
    final key = day.toIso8601String().substring(0, 10);
    final cap = limits[key];
    if (cap != null) return min(cap, opening);
    if (days <= 1) return opening;
    if (factor == 1 && windows.isEmpty) return (opening / days).ceil();
    final extra = windows.entries
        .where(
          (e) =>
              e.key.compareTo(key) >= 0 &&
              DateTime.parse('${e.key}T00:00:00Z').difference(day).inDays <
                  days,
        )
        .fold<int>(0, (a, e) => a + e.value);
    final base = max(0, opening - extra);
    return min(
      opening,
      (base * units(day) / totalUnits(day, days)).ceil() + (windows[key] ?? 0),
    );
  }

  Rhythm edit({
    ReaderProfile? profile,
    int? free,
    int? factor,
    List<int>? freeWeights,
    Map<String, int>? limits,
    Map<String, List<int>>? styles,
    String? mode,
    Map<String, int>? windows,
    int? baseline,
  }) => Rhythm(
    profile: profile ?? this.profile,
    free: free ?? this.free,
    factor: factor ?? this.factor,
    freeWeights: freeWeights ?? this.freeWeights,
    limits: limits ?? this.limits,
    styles: styles ?? this.styles,
    mode: mode ?? this.mode,
    windows: windows ?? this.windows,
    baseline: baseline ?? this.baseline,
  );
  Rhythm fresh() => edit(limits: {}, styles: {}, windows: {}, baseline: 0);
  Map<String, dynamic> toJson() => {
    'profile': profile.name,
    'free': free,
    'factor': factor,
    'freeWeights': freeWeights,
    'limits': limits,
    'styles': styles,
    'mode': mode,
    'windows': windows,
    'baseline': baseline,
  };
  factory Rhythm.fromJson(Map? data) {
    if (data == null) return const Rhythm();
    bool day(String key) =>
        key.length == 10 &&
        DateTime.tryParse(key)?.toIso8601String().substring(0, 10) == key;
    List<int> weights(dynamic input) {
      final w = List<int>.from(input);
      if (w.length != 5 ||
          w.any((n) => n < 0 || n > 18120) ||
          w.every((n) => n == 0)) {
        throw const FormatException();
      }
      return List.unmodifiable(w);
    }

    Map<String, int> amounts(String key) {
      final values = Map<String, int>.from(data[key] ?? {});
      if (values.length > 5000 ||
          values.entries.any(
            (e) => !day(e.key) || e.value < 0 || e.value > 18120,
          )) {
        throw const FormatException();
      }
      return Map.unmodifiable(values);
    }

    final mode = data['mode'] ?? 'Everyday';
    if (!const [
      'Everyday',
      'Ramadan',
      'Travel',
      'Study',
      'Custom',
    ].contains(mode)) {
      throw const FormatException();
    }
    final styles = <String, List<int>>{};
    (data['styles'] as Map? ?? {}).forEach((k, v) {
      if (!day(k)) throw const FormatException();
      styles[k] = weights(v);
    });
    return Rhythm(
      profile: ReaderProfile.values.byName(data['profile'] ?? 'regular'),
      free: RangeError.checkValueInInterval(data['free'] ?? 96, 0, 127),
      factor: RangeError.checkValueInInterval(data['factor'] ?? 1, 1, 4),
      baseline: RangeError.checkValueInInterval(
        data['baseline'] ?? 0,
        0,
        18120,
      ),
      freeWeights: (data['freeWeights'] as List? ?? []).isEmpty
          ? const []
          : weights(data['freeWeights']),
      mode: mode,
      limits: amounts('limits'),
      styles: styles,
      windows: amounts('windows'),
    );
  }
}

class ReminderPreferences {
  const ReminderPreferences({
    this.style = 'Balanced',
    this.from,
    this.to,
    this.routines = const {},
    this.review,
    this.followUp = false,
    this.easeBack = true,
  });
  // Durable slot IDs, independent of translated labels. Times are local minutes.
  static const labels = [
    'After breakfast',
    'Midday break',
    'After work or school',
    'Before bed',
  ];
  static const defaults = [480, 780, 1020, 1260];
  final Map<int, int> routines;
  final int? review;
  final bool followUp, easeBack;
  bool get hasSchedule => routines.isNotEmpty || review != null;
  static int? _minute(dynamic value) =>
      value is int && value >= 0 && value < 1440 ? value : null;
  final String style;
  final int? from, to;
  bool quiet(int minute) {
    final a = from, b = to;
    if (a == null || b == null || a == b) return false;
    return a < b ? minute >= a && minute < b : minute >= a || minute < b;
  }

  Map<String, dynamic> toJson() => {
    'style': style,
    'from': from,
    'to': to,
    'routines': {for (final e in routines.entries) e.key.toString(): e.value},
    'review': review,
    'followUp': followUp,
    'easeBack': easeBack,
  };
  factory ReminderPreferences.fromJson(Map? data) {
    final times = data?['routines'];
    return ReminderPreferences(
      style: const ['Gentle', 'Balanced', 'Focused'].contains(data?['style'])
          ? data!['style']
          : 'Balanced',
      from: _minute(data?['from']),
      to: _minute(data?['to']),
      routines: {
        if (times is Map)
          for (int i = 0; i < labels.length; i++)
            if (_minute(times[i.toString()]) case final int m) i: m,
      },
      review: _minute(data?['review']),
      followUp: data?['followUp'] == true,
      easeBack: data?['easeBack'] != false,
    );
  }
}
