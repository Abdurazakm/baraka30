import 'dart:math' as math;
import 'package:adhan/adhan.dart';

/// Signed clockwise turn, including when crossing true north.
double bearingDelta(double target, double heading) =>
    (target - heading + 180) % 360 - 180;

class QiblaTarget {
  QiblaTarget(Coordinates place)
    : bearing = Qibla(place).direction % 360,
      distanceKm = _distance(place, Qibla.MAKKAH);

  final double bearing;
  final double distanceKm;

  String get degrees => '${(bearing * 10).round() % 3600 / 10}°';

  // Close to the Kaaba, even a small position error can reverse the bearing.
  bool get tooClose => distanceKm < 0.1;

  bool needsLocalGuidance({String? city, double? accuracyMeters}) =>
      tooClose ||
      (city != null && distanceKm < 10) ||
      (accuracyMeters ?? 0) > distanceKm * 100;

  static double _distance(Coordinates from, Coordinates to) {
    const rad = math.pi / 180;
    final y = math.sin((to.latitude - from.latitude) * rad / 2);
    final x = math.sin((to.longitude - from.longitude) * rad / 2);
    final a =
        y * y +
        math.cos(from.latitude * rad) * math.cos(to.latitude * rad) * x * x;
    return 2 * 6371.0088 * math.asin(math.sqrt(a.clamp(0, 1)));
  }
}

enum CompassStatus {
  preview,
  starting,
  tilted,
  calibrate,
  tracking,
  unavailable,
  denied,
}

class CompassReading {
  const CompassReading(this.status, [this.heading, this.accuracy]);

  final CompassStatus status;
  final double? heading;
  final double? accuracy;

  // The native channel reports clockwise degrees from true north, whether
  // the screen faces up, sensor reliability and optional error in degrees.
  factory CompassReading.fromEvent(dynamic event) {
    if (event is! List || event.length < 3 || event[0] is! num) {
      return const CompassReading(CompassStatus.unavailable);
    }
    if (event[1] != true) return const CompassReading(CompassStatus.tilted);
    final heading = (event[0] as num).toDouble();
    final error = event.length > 3 && event[3] is num
        ? (event[3] as num).toDouble()
        : null;
    if (event[2] != true ||
        !heading.isFinite ||
        (error != null && (!error.isFinite || error < 0 || error > 20))) {
      return const CompassReading(CompassStatus.calibrate);
    }
    return CompassReading(CompassStatus.tracking, heading % 360, error);
  }

  bool aligned(double bearing) =>
      heading != null &&
      accuracy != null &&
      accuracy! <= 10 &&
      bearingDelta(bearing, heading!).abs() < 5;
}
