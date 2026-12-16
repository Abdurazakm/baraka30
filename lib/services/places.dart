import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as zones;

const cities = {
  'Addis Ababa': (9.03, 38.74),
  'Riyadh': (24.71, 46.68),
  'Makkah': (21.39, 39.86),
  'Madinah': (24.47, 39.61),
  'Jeddah': (21.54, 39.17),
  'Dire Dawa': (9.6, 41.85),
};
final places = {...cities};
final zoneIds = <String, String>{
  for (final c in cities.keys)
    c: ['Addis Ababa', 'Dire Dawa'].contains(c)
        ? 'Africa/Addis_Ababa'
        : 'Asia/Riyadh',
};

class PrayerPlaces {
  static Future<void> load() async {
    zones.initializeTimeZones();
    final json =
        jsonDecode(await rootBundle.loadString('assets/places/cities.json'))
            as Map;
    final known = tz.timeZoneDatabase.locations;
    for (final e in json.entries) {
      final a = e.value as List;
      if (!known.containsKey(a[2])) continue;
      places[e.key] = ((a[0] as num).toDouble(), (a[1] as num).toDouble());
      zoneIds[e.key] = a[2];
    }
  }
}

// Return wall-clock fields only. Durations always compare the original instants.
DateTime prayerClock(DateTime instant, String? city) {
  if (city == null || city.isEmpty) return instant.toLocal();
  final zone = zoneIds[city];
  if (zone == null) throw ArgumentError('Unknown prayer city');
  if (cities.containsKey(city)) {
    return instant.toUtc().add(const Duration(hours: 3));
  }
  final offset = tz
      .getLocation(zone)
      .timeZone(instant.millisecondsSinceEpoch)
      .offset;
  return instant.toUtc().add(Duration(milliseconds: offset));
}
