import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:baraka30/screens/prayer_screen.dart';
import 'package:baraka30/screens/qibla_screen.dart';
import 'package:baraka30/services/ethiopian_date.dart';
import 'package:baraka30/services/daily_checklist.dart';
import 'package:baraka30/features/adhkar/data/library.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(PrayerPlaces.load);
  setUp(() => SharedPreferences.setMockInitialValues({}));
  test('Offline locations, DST, new day and partial-hour offsets', () {
    expect(places.length, greaterThan(30000));
    final winter = DateTime.utc(2026, 1, 1);
    final summer = DateTime.utc(2026, 7, 1);
    expect(prayerClock(winter, 'London, United Kingdom').hour, 0);
    expect(prayerClock(summer, 'London, United Kingdom').hour, 1);
    expect(prayerClock(winter, 'Kathmandu, Nepal').minute, 45);
    expect(prayerClock(winter, 'New York City, United States').day, 31);
    expect(bearingDelta(1, 359), 2);
    expect(bearingDelta(358, 2), -4);
  });
  test(
    'Prayer alerts observe date and Asr settings with unique future IDs',
    () async {
      final p = await SharedPreferences.getInstance();
      expect(alertPlan(p, DateTime.now(), prayerKeys.toSet(), 0), isEmpty);
      for (final name in [
        'Riyadh',
        'Addis Ababa',
        'London, United Kingdom',
        'Sydney, Australia',
        'Tokyo, Japan',
      ]) {
        await p.setString('prayer.city', name);
        final now = DateTime.utc(2026, 3, 26);
        final alerts = alertPlan(p, now, prayerKeys.toSet(), 10);
        expect(alerts.length, inInclusiveRange(34, 36), reason: name);
        expect(alerts.map((e) => e.id).toSet().length, alerts.length);
        expect(alerts.every((x) => x.time.isAfter(now)), isTrue);
        final place = selectedPlace(p)!;
        final date = prayerClock(now, name);
        for (final method in methods.keys) {
          final a = calculate(place, date, false, method: method)!;
          expect(prayerClock(a.dhuhr, name).day, date.day);
          expect(
            calculate(place, date, true, method: method)!.asr.isAfter(a.asr),
            isTrue,
          );
        }
      }
    },
  );
  test('Pagume and Ethiopian midnight conversions use calendar days', () {
    expect(
      EthiopianDate.fromCivil(DateTime(2023, 9, 11)).label(false),
      'Pagume 6, 2015',
    );
    expect(
      EthiopianDate.fromCivil(DateTime(2023, 9, 12)).label(false),
      'Meskerem 1, 2016',
    );
    expect(
      EthiopianDate.fromCivil(DateTime(2025, 9, 11)).label(false),
      'Meskerem 1, 2018',
    );
    expect(EthiopianDate.clock(DateTime(2026, 1, 1, 6)), '12:00 day');
    expect(EthiopianDate.clock(DateTime(2026, 1, 1, 18)), '12:00 night');
    expect(EthiopianDate.clock(DateTime(2026, 1, 1)), '6:00 night');
  });
  test(
    'Daily sessions survive reopening, combine once and undo without clearing manual work',
    () async {
      final p = await SharedPreferences.getInstance();
      final store = ReadingStore(p);
      final now = DateTime(2026, 12, 15);
      final day = store.day(now);
      final all = (await AdhkarRepository.load()).categories;
      final morning = all[132], evening = all[133];
      await store.remember(morning, 4, now);
      expect(ReadingStore(p).resume(morning, now), 4);
      expect(store.resume(morning, DateTime(2026, 12, 16)), 0);
      for (final c in [morning, evening]) {
        for (final x
            in c.entries.expand((e) => e.items).where((x) => x.recitable)) {
          await store.change('${c.id}.${x.id}', x.target, now);
        }
        expect(await store.syncDaily(c, now), isTrue);
        expect(await store.syncDaily(c, now), isFalse);
        expect(DailyChecklist.checked(p, day, 'dhikr'), c == evening);
      }
      final item = morning.entries.first.items.first;
      await store.change('133.${item.id}', 0, now);
      await store.syncDaily(morning, now);
      expect(DailyChecklist.checked(p, day, 'dhikr'), isFalse);
      await DailyChecklist.write(p, day, 'dhikr', true, 5);
      await DailyChecklist.syncSessions(p, day);
      expect(DailyChecklist.checked(p, day, 'dhikr'), isTrue);
    },
  );
}
