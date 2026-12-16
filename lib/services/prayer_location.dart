import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'places.dart';

// Schedule listeners also renew alarms. Permission checks alone must not do so.
final locationChanges = ValueNotifier<int>(0);

enum LocationStatus {
  idle,
  checking,
  ready,
  serviceOff,
  denied,
  deniedForever,
  unable,
}

/// A saved city is an explicit override. Otherwise use a foreground device fix,
/// keeping the last successful coordinates available when offline.
class PrayerLocation extends ChangeNotifier {
  PrayerLocation._(this._prefs);
  static final _instances = Expando<PrayerLocation>();
  static PrayerLocation of(SharedPreferences prefs) =>
      _instances[prefs] ??= PrayerLocation._(prefs);

  static const updatedKey = 'last_location_updated_ms';
  final SharedPreferences _prefs;
  int _revision = 0;
  Future<bool>? _pending;
  LocationStatus _status = LocationStatus.idle;
  LocationStatus get status => _status;
  String? get _city => _prefs.getString('prayer.city');

  Future<void> selectCity(String city) async {
    if (!places.containsKey(city)) throw ArgumentError('Unknown prayer city');
    _revision++;
    _pending = null;
    _status = LocationStatus.idle;
    if (!await _prefs.setString('prayer.city', city)) {
      throw StateError('Could not save prayer city');
    }
    notifyListeners();
    locationChanges.value++;
  }

  /// Automatic checks never open a permission prompt or replace a city.
  /// Only setup confirmation and "Use my location" may do either.
  Future<bool> refresh({bool explicit = false}) {
    final previous = _city;
    if (!explicit && previous != null && previous.isNotEmpty) {
      return Future.value(false);
    }
    final pending = _pending;
    if (pending != null) {
      // A tap during the automatic permission check can authorize a prompt
      // without starting a second location lookup.
      if (explicit && _status != LocationStatus.checking) {
        _status = LocationStatus.checking;
        notifyListeners();
      }
      return pending;
    }
    final revision = _revision;
    // Some platform adapters throw synchronously. Publish the pending state
    // first so even that failure can clear the checking indicator.
    final request = Future.microtask(() => _locate(revision, previous))
        .whenComplete(() {
          if (_revision == revision) _pending = null;
        });
    _pending = request;
    // Keep both actions available during a silent foreground refresh.
    if (explicit) {
      _status = LocationStatus.checking;
      notifyListeners();
    }
    return request;
  }

  Future<bool> _locate(int revision, String? previous) async {
    bool active() => revision == _revision && _city == previous;
    bool finish(LocationStatus result) {
      if (revision != _revision) return false;
      _status = result;
      notifyListeners();
      return result == LocationStatus.ready;
    }

    try {
      if (!active()) return finish(LocationStatus.idle);
      if (!await Geolocator.isLocationServiceEnabled()) {
        return finish(LocationStatus.serviceOff);
      }
      var permission = await Geolocator.checkPermission();
      if (!active()) return finish(LocationStatus.idle);
      final explicit = _status == LocationStatus.checking;
      if (explicit && permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        return finish(LocationStatus.deniedForever);
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        return finish(explicit ? LocationStatus.denied : LocationStatus.idle);
      }
      if (!active()) return finish(LocationStatus.idle);
      final fix = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!active()) return finish(LocationStatus.idle);
      final lat = fix.latitude, lng = fix.longitude;
      if (!lat.isFinite || !lng.isFinite || lat.abs() > 90 || lng.abs() > 180) {
        return finish(LocationStatus.unable);
      }

      final changed =
          previous != null ||
          _prefs.getDouble('user_lat') != lat ||
          _prefs.getDouble('user_lng') != lng;
      // SharedPreferences updates its in-memory values synchronously. Start
      // both writes together so readers never see a mixed coordinate pair.
      final saved = await Future.wait([
        if (changed) _prefs.setDouble('user_lat', lat),
        if (changed) _prefs.setDouble('user_lng', lng),
        _prefs.setInt(updatedKey, DateTime.now().millisecondsSinceEpoch),
      ]);
      if (!active()) return finish(LocationStatus.idle);
      if (saved.contains(false)) return finish(LocationStatus.unable);
      // Keep a manually chosen city in effect until a fresh fix is saved.
      if (previous != null && !await _prefs.remove('prayer.city')) {
        return finish(LocationStatus.unable);
      }
      if (revision != _revision) return false;
      if (changed) locationChanges.value++;
      return finish(LocationStatus.ready);
    } catch (_) {
      return finish(LocationStatus.unable);
    }
  }
}
