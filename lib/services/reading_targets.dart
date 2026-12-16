// Use the same civil month as ProgressResetService. Standalone plans
// can use their own length, including 29 or 30 days for Ramadan.
int quota(int total, int sections, int index) {
  if (total < 0 || sections < 1 || index < 0 || index >= sections) {
    throw ArgumentError();
  }
  return total ~/ sections + (index < total % sections ? 1 : 0);
}

int dailyPagesFor(int rounds, DateTime date) {
  final days = DateTime(date.year, date.month + 1, 0).day;
  return quota(604 * rounds, days, date.day - 1);
}

int prayerPagesFor(int rounds, DateTime date, int index) =>
    quota(dailyPagesFor(rounds, date), 5, index);

// Round one keeps legacy IDs 1..604. Each later round has its own 604 IDs.
class ReadingRound {
  final int number;
  final Set<int> pages;
  const ReadingRound(this.number, this.pages);

  factory ReadingRound.fromRecords(Iterable<String> records, int rounds) {
    final ids = records
        .map(int.tryParse)
        .whereType<int>()
        .where((i) => i > 0 && i <= 604 * rounds)
        .toSet();
    for (int round = 1; round <= rounds; round++) {
      final offset = (round - 1) * 604;
      final pages = {
        for (final id in ids)
          if (id > offset && id <= offset + 604) id - offset,
      };
      if (pages.length < 604 || round == rounds) {
        return ReadingRound(round, pages);
      }
    }
    throw ArgumentError('Invalid round count');
  }
  String record(int page) {
    RangeError.checkValueInInterval(page, 1, 604);
    return ((number - 1) * 604 + page).toString();
  }
}

// A preview only. Never modifies the saved plan or completed page IDs.
class ReadingPace {
  final int remaining, days;
  const ReadingPace._(this.remaining, this.days);

  factory ReadingPace.forMonth(DateTime now, int rounds, int completed) {
    if (rounds < 1 || completed < 0 || completed > rounds * 604) {
      throw ArgumentError('Invalid reading progress');
    }
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    return ReadingPace._(604 * rounds - completed, lastDay - now.day + 1);
  }

  int get today => quota(remaining, days, 0);
  List<int> get schedule =>
      List.generate(days, (i) => quota(remaining, days, i));
}
