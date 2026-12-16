// Run with flutter test --no-pub tool/prayer_comparison.dart
// Reference downloads are deliberately outside the mobile application.
import 'dart:convert';
import 'dart:io';
import 'package:adhan/adhan.dart';
import 'package:baraka30/services/prayer_schedule.dart';
import 'package:baraka30/services/places.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Measure differences without treating comparison as approval', () {
    final output = StringBuffer(
      'city,date,prayer,app,comparison,app_minus_comparison_minutes\n',
    );
    for (final (city, file) in [
      ('Addis Ababa', 'addis'),
      ('Riyadh', 'riyadh'),
    ]) {
      final (lat, lng) = cities[city]!;
      final data = jsonDecode(File('build/$file-test.json').readAsStringSync());
      expect(data['code'], 200);
      expect(data['data'].length, 31);
      final stats = <String, Map<int, int>>{};
      for (int i = 1; i <= 31; i++) {
        final row = data['data'][i - 1];
        final meta = row['meta'];
        expect(meta['method']['id'], 3);
        expect(meta['latitude'], closeTo(lat, 0.0001));
        expect(meta['longitude'], closeTo(lng, 0.0001));
        expect(meta['school'], 'STANDARD');
        final date = DateTime.utc(2026, 12, i);
        final expectedDate = '${i.toString().padLeft(2, "0")}-12-2026';
        expect(row['date']['gregorian']['date'], expectedDate);
        final calculated = calculate(Coordinates(lat, lng), date, false)!;
        for (final x in schedule(calculated).entries) {
          final name = x.key.name;
          final label = name[0].toUpperCase() + name.substring(1);
          final value = (row['timings'][label] as String).split(' ').first;
          final ref = value.split(':').map(int.parse).toList();
          final local = prayerClock(x.value, city);
          final offset = local
              .difference(DateTime.utc(2026, 12, i, ref[0], ref[1]))
              .inMinutes;
          (stats[label] ??= {}).update(offset, (n) => n + 1, ifAbsent: () => 1);
          output.writeln(
            '$city,$expectedDate,$label,${local.toIso8601String().substring(11, 16)},$value,$offset',
          );
        }
      }
      stdout.writeln('$city $stats');
    }
    File('audit/prayer_comparison.csv').writeAsStringSync(output.toString());
  });
}
