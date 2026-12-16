import 'package:adhan/adhan.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'places.dart';

const methods = {
  CalculationMethod.muslim_world_league: 'Muslim World League',
  CalculationMethod.egyptian: 'Egyptian General Authority',
  CalculationMethod.karachi: 'University of Islamic Sciences, Karachi',
  CalculationMethod.dubai: 'Dubai',
  CalculationMethod.kuwait: 'Kuwait',
  CalculationMethod.singapore: 'Singapore',
  CalculationMethod.moon_sighting_committee: 'Moonsighting Committee',
};
CalculationMethod prayerMethod(SharedPreferences p) => methods.keys.firstWhere(
  (m) => m.name == p.getString('prayer.method'),
  orElse: () => CalculationMethod.muslim_world_league,
);

Coordinates? selectedPlace(SharedPreferences p) {
  final name = p.getString('prayer.city');
  final city = places[name];
  if (name != null && name.isNotEmpty && city == null) return null;
  if (city != null) return Coordinates(city.$1, city.$2);
  final lat = p.getDouble('user_lat'), lng = p.getDouble('user_lng');
  if (lat == null ||
      lng == null ||
      !lat.isFinite ||
      !lng.isFinite ||
      lat.abs() > 90 ||
      lng.abs() > 180) {
    return null;
  }
  return Coordinates(lat, lng);
}

PrayerTimes? calculate(
  Coordinates place,
  DateTime date,
  bool hanafi, {
  CalculationMethod method = CalculationMethod.muslim_world_league,
}) {
  try {
    final params = method.getParameters()
      ..madhab = hanafi ? Madhab.hanafi : Madhab.shafi;
    final times = PrayerTimes.utc(place, DateComponents.from(date), params);
    return times.fajr.isBefore(times.sunrise) &&
            times.sunrise.isBefore(times.dhuhr) &&
            times.dhuhr.isBefore(times.asr) &&
            times.asr.isBefore(times.maghrib) &&
            times.maghrib.isBefore(times.isha)
        ? times
        : null;
  } catch (_) {
    return null;
  }
}

Map<Prayer, DateTime> schedule(PrayerTimes times) => {
  Prayer.fajr: times.fajr,
  Prayer.dhuhr: times.dhuhr,
  Prayer.asr: times.asr,
  Prayer.maghrib: times.maghrib,
  Prayer.isha: times.isha,
};
MapEntry<Prayer, DateTime>? upcoming(
  PrayerTimes times,
  DateTime now,
  Coordinates place,
  bool hanafi, {
  String? city,
  CalculationMethod method = CalculationMethod.muslim_world_league,
}) {
  for (final entry in schedule(times).entries) {
    if (entry.value.isAfter(now)) return entry;
  }
  final local = prayerClock(now, city);
  final next = calculate(
    place,
    DateTime.utc(local.year, local.month, local.day + 1),
    hanafi,
    method: method,
  );
  return next == null ? null : MapEntry(Prayer.fajr, next.fajr);
}

const prayerKeys = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
const prayerLeadMinutes = [0, 5, 10, 15, 20, 30, 45, 60];
typedef PrayerAlert = ({String prayer, DateTime time, int id});
List<PrayerAlert> alertPlan(
  SharedPreferences p,
  DateTime now,
  Set<String> enabled,
  int early, {
  bool beforeFajr = false,
}) {
  final place = selectedPlace(p);
  if (place == null ||
      enabled.isEmpty ||
      !(beforeFajr ? const [15, 30, 45, 60, 90] : prayerLeadMinutes).contains(
        early,
      )) {
    return [];
  }
  final city = p.getString('prayer.city');
  final today = prayerClock(now, city);
  final result = <PrayerAlert>[];
  for (int day = 0; day <= 7; day++) {
    final date = DateTime.utc(today.year, today.month, today.day + day);
    final times = calculate(
      place,
      date,
      p.getBool('prayer.hanafi') ?? false,
      method: prayerMethod(p),
    );
    if (times == null) continue;
    for (final e in schedule(times).entries) {
      final time = e.value.subtract(Duration(minutes: early));
      if (enabled.contains(e.key.name) &&
          time.isAfter(now) &&
          !time.isAfter(now.add(const Duration(days: 7)))) {
        result.add((
          prayer: e.key.name,
          time: time,
          id: 2300 + day * 5 + prayerKeys.indexOf(e.key.name),
        ));
      }
    }
  }
  return result;
}

// Maghrib and sunrise in the prayer timetable may include preset offsets.
// Derive daylight from the same solar calculation without those offsets.
class Daylight {
  final DateTime sunrise, sunset;
  const Daylight(this.sunrise, this.sunset);

  static Daylight? from(PrayerTimes times, CalculationMethod method) {
    final params = method.getParameters();
    if (params.maghribAngle != null) return null;
    final offsets = params.methodAdjustments;
    final rise = times.sunrise.subtract(Duration(minutes: offsets.sunrise));
    final set = times.maghrib.subtract(Duration(minutes: offsets.maghrib));
    return rise.isBefore(set) ? Daylight(rise, set) : null;
  }

  double? fraction(DateTime now) {
    if (now.isBefore(sunrise) || !now.isBefore(sunset)) return null;
    return now.difference(sunrise).inMilliseconds /
        sunset.difference(sunrise).inMilliseconds;
  }
}
