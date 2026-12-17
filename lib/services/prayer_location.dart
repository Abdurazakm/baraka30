import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'places.dart';
import 'location_service_status.dart';
import 'language_catalog.dart';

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
class PrayerLocation extends ChangeNotifier with WidgetsBindingObserver {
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

  static const _travelKey = 'prayer.travelSync';
  static const _distance = 1000;
  static bool get supportsTravel =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  bool get automatic => _city == null || _city!.isEmpty;
  bool get travel =>
      supportsTravel && automatic && _prefs.getBool(_travelKey) == true;
  StreamSubscription<void>? _positions;
  int _watchers = 0;
  int _streamId = 0;
  bool _visible = true;
  bool _authorized = false;
  DateTime? _lastFix;

  // Home and Prayer can both be mounted in the tab stack. Share one stream.
  void startWatching() {
    if (++_watchers != 1) return;
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    _visible =
        binding.lifecycleState == null ||
        binding.lifecycleState == AppLifecycleState.resumed;
    if (_visible) unawaited(refresh());
  }

  void stopWatching() {
    if (--_watchers != 0) return;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_stopStream());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _visible = true;
      unawaited(refresh());
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _visible = false;
      if (!travel || state == AppLifecycleState.detached) {
        unawaited(_stopStream());
      }
    }
  }

  Future<bool> setTravel(bool value) async {
    if (!supportsTravel || !automatic) return false;
    if (!await _prefs.setBool(_travelKey, value)) return false;
    await _stopStream();
    if (value && automatic) {
      await refresh();
      if (_positions == null) await _prefs.remove(_travelKey);
    } else {
      _startStream();
    }
    notifyListeners();
    return travel == value;
  }

  Future<void> _stopStream() async {
    ++_streamId;
    final old = _positions;
    _positions = null;
    await old?.cancel();
  }

  void _startStream() {
    if (_watchers == 0 ||
        !_visible ||
        !_authorized ||
        !automatic ||
        _positions != null) {
      return;
    }
    final id = ++_streamId;
    final lang = InterfaceLanguage.fromCode(
      _prefs.getString('app_language_code'),
    );
    final settings = supportsTravel
        ? AndroidSettings(
            accuracy: LocationAccuracy.medium,
            distanceFilter: _distance,
            intervalDuration: const Duration(minutes: 2),
            foregroundNotificationConfig: travel
                ? ForegroundNotificationConfig(
                    notificationTitle:
                        'Baraka · ${lang.localize("Prayer times")}',
                    notificationText: lang == AppLanguage.amharic
                        ? 'በጉዞ ላይ የሰላት ሰዓት እየታደሰ ነው'
                        : lang.localize('Updating prayer times as you travel'),
                    notificationIcon: const AndroidResource(name: 'ic_azan'),
                    setOngoing: true,
                  )
                : null,
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.medium,
            distanceFilter: _distance,
          );
    void unavailable() {
      if (id != _streamId) return;
      _positions = null;
      _status = LocationStatus.unable;
      notifyListeners();
    }

    try {
      _positions = Geolocator.getPositionStream(locationSettings: settings)
          .asyncMap<void>((fix) async {
            if (id != _streamId ||
                !automatic ||
                _pending != null ||
                (!_visible && !travel) ||
                !_valid(fix) ||
                (_lastFix != null && !fix.timestamp.isAfter(_lastFix!))) {
              return;
            }
            final lat = _prefs.getDouble('user_lat'),
                lng = _prefs.getDouble('user_lng');
            if (lat != null &&
                lng != null &&
                Geolocator.distanceBetween(
                      lat,
                      lng,
                      fix.latitude,
                      fix.longitude,
                    ) <
                    _distance) {
              return;
            }
            final revision = _revision;
            if (await _saveFix(fix, revision, _city) && id == _streamId) {
              _status = LocationStatus.ready;
              notifyListeners();
            }
          })
          .listen(
            (_) {},
            onError: (Object _) => unavailable(),
            onDone: unavailable,
            cancelOnError: true,
          );
    } catch (_) {
      unavailable();
    }
  }

  Future<void> selectCity(String city) async {
    if (!places.containsKey(city)) throw ArgumentError('Unknown prayer city');
    _revision++;
    _pending = null;
    _status = LocationStatus.idle;
    final stopping = _stopStream();
    if (!await _prefs.setString('prayer.city', city)) {
      throw StateError('Could not save prayer city');
    }
    await stopping;
    if (_prefs.containsKey(_travelKey)) await _prefs.remove(_travelKey);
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
          if (_revision == revision) {
            _pending = null;
            if (_authorized) {
              _startStream();
            } else {
              unawaited(_stopStream());
            }
          }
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
      _authorized = false;
      if (!await locationServicesEnabled()) {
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
      _authorized = true;
      final fix = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!active()) return finish(LocationStatus.idle);
      if (!_valid(fix) || !await _saveFix(fix, revision, previous)) {
        return finish(LocationStatus.unable);
      }
      return finish(LocationStatus.ready);
    } catch (_) {
      return finish(LocationStatus.unable);
    }
  }

  static bool _valid(Position fix) =>
      fix.latitude.isFinite &&
      fix.longitude.isFinite &&
      fix.latitude.abs() <= 90 &&
      fix.longitude.abs() <= 180;

  Future<bool> _saveFix(Position fix, int revision, String? previous) async {
    final lat = fix.latitude, lng = fix.longitude;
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
    if (_revision != revision || _city != previous || saved.contains(false)) {
      return false;
    }
    // Keep a manually chosen city in effect until a fresh fix is saved.
    if (previous != null && !await _prefs.remove('prayer.city')) {
      return false;
    }
    if (revision != _revision) return false;
    _lastFix = fix.timestamp;
    if (changed) locationChanges.value++;
    return true;
  }
}
