import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'qibla.dart';

/// Collect a short, continuous group of reliable readings before allowing
/// a room reference. A single well-rated reading can still be in motion.
class SteadyHeading {
  SteadyHeading(this.changed);
  final void Function() changed;
  static const hold = Duration(milliseconds: 1500);
  Timer? _expiry, _window;
  double? _anchor;
  double _total = 0, _min = 0, _max = 0;
  int _count = 0;
  int sequence = 0;
  bool get collecting => _anchor != null;
  double? heading;

  void reset() {
    _expiry?.cancel();
    _window?.cancel();
    heading = _anchor = null;
    _count = 0;
    _total = _min = _max = 0;
  }

  void add(CompassReading reading) {
    final value = reading.heading;
    if (reading.status != CompassStatus.tracking ||
        value == null ||
        (reading.accuracy ?? double.infinity) > 10) {
      reset();
      return;
    }
    var delta = bearingDelta(value, _anchor ?? value);
    if (delta - _min > 3 || _max - delta > 3) {
      reset();
      delta = 0;
    }
    if (!collecting) {
      sequence++;
      _anchor = value;
      _window = Timer(hold, () {
        if (_count >= 3) {
          // Average offsets from the first sample so 359° and 1° give north.
          heading = (_anchor! + _total / _count) % 360;
        } else {
          reset();
        }
        changed();
      });
    }
    if (delta < _min) _min = delta;
    if (delta > _max) _max = delta;
    _total += delta;
    _count++;
    _expiry?.cancel();
    _expiry = Timer(const Duration(milliseconds: 1200), () {
      reset();
      changed();
    });
  }
}

/// The signed turn from a fixed landmark, never a GPS position or photo.
class QiblaRoom {
  const QiblaRoom(this.name, this.landmark, this.turn);
  final String name, landmark;
  final double turn;
  static const key = 'qibla.rooms.v1';

  static Future<List<QiblaRoom>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final result = <QiblaRoom>[];
    for (final entry in prefs.getStringList(key) ?? const <String>[]) {
      try {
        if (jsonDecode(entry) case [String name, String landmark, num turn]) {
          if (name.trim().isNotEmpty &&
              landmark.trim().isNotEmpty &&
              turn.abs() <= 180) {
            result.add(QiblaRoom(name, landmark, turn.toDouble()));
          }
        }
      } on FormatException {
        // One damaged entry should not hide the other rooms.
      }
    }
    return result;
  }

  static Future<bool> write(List<QiblaRoom> rooms) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.setStringList(key, [
      for (final room in rooms)
        jsonEncode([room.name, room.landmark, room.turn]),
    ]);
  }
}
