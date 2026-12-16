import 'folios.dart';
import 'rhythm.dart';
import 'dart:math';

/// UTC midnight represents a civil date, never an alarm instant. This keeps
/// subtraction in whole days across changes in the local UTC offset.
DateTime civil(DateTime time) => DateTime.utc(time.year, time.month, time.day);
String dayId(DateTime date) => date.toIso8601String().substring(0, 10);

const mushafPages = 604;
const equalWeights = [1, 1, 1, 1, 1];

class KhatmahPlan {
  KhatmahPlan({
    required DateTime start,
    this.rounds = 1,
    this.days = 30,
    this.first = 1,
    List<int> weights = equalWeights,
    Map<int, String> pages = const {},
    this.afterPrayer = false,
    this.evening,
    this.rhythm = const Rhythm(),
    this.partial = const {},
    this.folios = const {},
    this.targets = const {},
    this.activity = const {},
    this.times = const {},
    this.opened,
  }) : start = civil(start),
       weights = List.unmodifiable(weights),
       pages = Map.unmodifiable(pages) {
    RangeError.checkValueInInterval(rounds, 1, 30);
    RangeError.checkValueInInterval(days, 1, 604);
    RangeError.checkValueInInterval(first, 1, mushafPages);
    if (weights.length != 5 ||
        weights.any((w) => w < 0 || w > 99) ||
        !weights.any((w) => w > 0)) {
      throw ArgumentError('Choose at least one prayer');
    }
    if (evening != null) RangeError.checkValueInInterval(evening!, 0, 1439);
    if (pages.keys.any((id) => id < first || id > end)) {
      throw ArgumentError('Invalid page');
    }
  }

  final DateTime start;
  final int rounds, days, first;
  final List<int> weights;

  /// Absolute page ID -> credited local date. An empty date denotes an
  /// imported mark whose original reading date is unknown.
  final Map<int, String> pages;
  final Rhythm rhythm;
  final Map<int, String> partial;
  final Set<int> folios;
  final Map<String, int> targets;
  // Each activity key is a civil date, session type and four-hour period.
  final Map<String, int> activity;
  final Map<int, int> times;
  final DateTime? opened;
  final bool afterPrayer;
  final int? evening;

  int get end => rounds * mushafPages;
  int get total => end - first + 1;
  int get remaining => total - pages.length;
  DateTime get deadline => start.add(Duration(days: days - 1));
  static int number(int id) => (id - 1) % mushafPages + 1;
  Iterable<int> get unread sync* {
    for (int id = first; id <= end; id++) {
      if (!pages.containsKey(id)) yield id;
    }
  }

  late final int? next = unread.firstOrNull;
  int get round => ((next ?? end) - 1) ~/ mushafPages + 1;
  int get offset => (round - 1) * mushafPages;
  int get roundStart => round == 1 ? first : 1;
  int idFor(int page) =>
      offset + RangeError.checkValueInInterval(page, 1, mushafPages);

  KhatmahPlan edit({
    DateTime? start,
    int? rounds,
    int? days,
    int? first,
    List<int>? weights,
    Map<int, String>? pages,
    bool? afterPrayer,
    int? evening,
    bool clearEvening = false,
    Rhythm? rhythm,
    Map<int, String>? partial,
    Set<int>? folios,
    Map<String, int>? targets,
    Map<String, int>? activity,
    Map<int, int>? times,
    bool restart = false,
  }) => KhatmahPlan(
    start: start ?? this.start,
    rounds: rounds ?? this.rounds,
    days: days ?? this.days,
    first: first ?? this.first,
    weights: weights ?? this.weights,
    pages: pages ?? this.pages,
    afterPrayer: afterPrayer ?? this.afterPrayer,
    evening: clearEvening ? null : evening ?? this.evening,
    rhythm: restart ? (rhythm ?? this.rhythm).fresh() : rhythm ?? this.rhythm,
    partial: restart ? {} : partial ?? this.partial,
    folios: restart ? {} : folios ?? this.folios,
    targets: restart ? {} : targets ?? this.targets,
    activity: restart ? {} : activity ?? this.activity,
    times: restart ? {} : times ?? this.times,
    opened: restart ? null : opened ?? this.start,
  );
  KhatmahPlan withPages(Map<int, String> records) => edit(
    pages: records,
    folios: folios.isEmpty
        ? folios
        : ({...folios}..removeAll([
            for (final id in pages.keys)
              if (!records.containsKey(id)) ...foliosFor(id),
          ])),
    partial: {
      for (final e in partial.entries)
        if (!records.containsKey(e.key)) e.key: e.value,
    },
    times: {
      for (final e in times.entries)
        if (records.containsKey(e.key)) e.key: e.value,
    },
  );
  Iterable<int> get assignments sync* {
    if (remaining == 0) return;
    final resume = resumeId;
    yield resume;
    yield* unread.where((id) => id != resume);
  }

  int get resumeId =>
      partial.keys
          .where(
            (id) =>
                id >= first &&
                id <= end &&
                !pages.containsKey(id) &&
                id > offset &&
                id <= offset + 604,
          )
          .lastOrNull ??
      next ??
      end;

  KhatmahPlan finishFolio(int folio, DateTime day) {
    if (folios.contains(folio) || (folio - 1) ~/ 610 != round - 1) return this;
    final read = {...folios, folio};
    final records = {...pages};
    for (final id in pagesForFolio(folio)) {
      if (id >= first && id <= end && foliosFor(id).every(read.contains)) {
        records[id] ??= dayId(day);
      }
    }
    return edit(folios: read).withPages(records);
  }

  KhatmahPlan mark(
    int id,
    DateTime day, {
    bool through = false,
    bool undo = false,
  }) {
    if (id < first || id > end) return this;
    if (undo) {
      if (!pages.containsKey(id)) return this;
      return withPages({...pages}..remove(id));
    }
    final from = through ? next : id;
    if (from == null || from > id || (!through && pages.containsKey(id))) {
      return this;
    }
    final records = {...pages};
    final date = dayId(day);
    for (int i = from; i <= id; i++) {
      records[i] ??= date;
    }
    return withPages(records);
  }

  late final Map<String, int> log = _counts();
  Map<String, int> _counts() {
    final counts = <String, int>{};
    for (final date in pages.values) {
      if (date.isNotEmpty) counts[date] = (counts[date] ?? 0) + 1;
    }
    return Map.unmodifiable(counts);
  }

  int streak(DateTime now, [Set<String> history = const {}]) {
    var day = civil(now);
    bool read() => log.containsKey(dayId(day)) || history.contains(dayId(day));
    if (!read()) day = day.subtract(const Duration(days: 1));
    int count = 0;
    while (read()) {
      count++;
      day = day.subtract(const Duration(days: 1));
    }
    return count;
  }

  ReadingDay on(DateTime date) {
    final left = deadline.difference(civil(date)).inDays + 1;
    final done = log[dayId(date)] ?? 0;
    // Use the opening balance. Today's target must not shrink as pages
    // are credited. After the deadline keep the unfinished balance visible.
    final day = civil(date);
    final target = rhythm.target(day, remaining + done, left.clamp(1, days));
    return ReadingDay(
      done,
      target,
      left,
      splitPages(target, rhythm.shares(day, weights)),
    );
  }

  Map<String, dynamic> toJson() => {
    'start': dayId(start),
    if (opened != null) 'opened': dayId(opened!),
    'rhythm': rhythm.toJson(),
    'folios': folios.toList(),
    'partial': {for (final e in partial.entries) '${e.key}': e.value},
    'targets': targets,
    'activity': activity,
    'times': {for (final e in times.entries) '${e.key}': e.value},
    'rounds': rounds,
    'days': days,
    'first': first,
    'weights': weights,
    'pages': {for (final e in pages.entries) e.key.toString(): e.value},
    'afterPrayer': afterPrayer,
    'evening': evening,
  };
  factory KhatmahPlan.fromJson(Map data) => KhatmahPlan(
    start: DateTime.parse(data['start']),
    opened: data['opened'] == null ? null : DateTime.parse(data['opened']),
    rhythm: Rhythm.fromJson(data['rhythm']),
    targets: _countsFrom(data['targets'], false),
    activity: _countsFrom(data['activity'], true),
    folios: {
      for (final id in (data['folios'] ?? []))
        RangeError.checkValueInInterval(id, 1, 18300),
    },
    partial: {
      for (final e in (data['partial'] as Map? ?? {}).entries)
        _id(e.key): _reference(e.value),
    },
    times: {
      for (final e in (data['times'] as Map? ?? {}).entries)
        _id(e.key): RangeError.checkValueInInterval(e.value, 1, 600),
    },
    rounds: data['rounds'],
    days: data['days'],
    first: data['first'],
    weights: List<int>.from(data['weights']),
    pages: {
      for (final e in (data['pages'] as Map).entries) int.parse(e.key): e.value,
    },
    afterPrayer: data['afterPrayer'],
    evening: data['evening'],
  );
}

int _id(String s) => RangeError.checkValueInInterval(int.parse(s), 1, 18120);
String _reference(String ref) {
  if (!RegExp(r'^[1-9]\d{0,2}:[1-9]\d{0,2}$').hasMatch(ref)) {
    throw const FormatException();
  }
  return ref;
}

Map<String, int> _countsFrom(Map? data, bool sessions) {
  final result = Map<String, int>.from(data ?? {});
  final pattern = sessions
      ? RegExp(r'^\d{4}-\d\d-\d\d/(read|revision|paper)/[0-5]$')
      : RegExp(r'^\d{4}-\d\d-\d\d$');
  if (result.entries.any(
    (e) =>
        !pattern.hasMatch(e.key) ||
        DateTime.tryParse(e.key.substring(0, 10)) == null ||
        e.value < 0 ||
        e.value > 86400,
  )) {
    throw const FormatException();
  }
  return result;
}

class ReadingDay {
  const ReadingDay(this.done, this.target, this.daysLeft, this.quotas);
  final int done, target, daysLeft;
  final List<int> quotas;
  int get left => max(0, target - done);
  double get progress => target == 0 ? 1 : min(1, done / target);
  int before(int index) => quotas.take(index).fold(0, (a, b) => a + b);
  int outstanding(int index) =>
      (before(index) + quotas[index] - done).clamp(0, quotas[index]);
  int get scheduled => quotas.where((n) => n > 0).length;
  int get completed => [
    for (int i = 0; i < 5; i++)
      if (quotas[i] > 0 && outstanding(i) == 0) i,
  ].length;
}

// Largest remainders preserve the exact daily sum, including tiny goals.
List<int> splitPages(int total, List<int> weights) {
  final sum = weights.reduce((a, b) => a + b);
  final result = [for (final w in weights) total * w ~/ sum];
  int remainder(int i) => total * weights[i] % sum;
  final order = [0, 1, 2, 3, 4]
    ..sort((a, b) {
      final byShare = remainder(b).compareTo(remainder(a));
      return byShare != 0 ? byShare : a.compareTo(b);
    });
  final extra = total - result.reduce((a, b) => a + b);
  for (final i in order.take(extra)) {
    result[i]++;
  }
  return result;
}
