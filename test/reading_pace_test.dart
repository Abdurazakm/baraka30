import 'package:baraka30/services/reading_targets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('redistribution counts today once and covers the month exactly', () {
    for (final month in [
      DateTime(2026, 2),
      DateTime(2028, 2),
      DateTime(2026, 4),
      DateTime(2026, 12),
    ]) {
      final days = DateTime(month.year, month.month + 1, 0).day;
      for (final done in [0, 49, 604, 610, 1207, 1208]) {
        final pace = ReadingPace.forMonth(month, 2, done);
        expect(pace.days, days);
        expect(pace.remaining, 1208 - done);
        expect(pace.schedule.fold<int>(0, (a, b) => a + b), pace.remaining);
        expect(
          pace.schedule.first - pace.schedule.last,
          inInclusiveRange(0, 1),
        );
      }
    }
  });
  test('final day, partial rounds and completed goals', () {
    final date = DateTime(2026, 12, 31, 23, 55);
    expect(ReadingPace.forMonth(date, 2, 1199).schedule, [9]);
    expect(ReadingPace.forMonth(date, 1, 604).today, 0);
    expect(ReadingPace.forMonth(DateTime(2026, 12, 30), 1, 601).schedule, [
      2,
      1,
    ]);
    expect(() => ReadingPace.forMonth(date, 1, 605), throwsArgumentError);
  });
}
