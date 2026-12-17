import 'dart:async';
import 'dart:math' as math;

import 'package:adhan/adhan.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';

import '../services/places.dart';
import '../services/location_service_status.dart';
import '../services/qibla.dart';
import '../services/qibla_room.dart';
import '../widgets/prayer_mat.dart';
import '../widgets/qibla_dial.dart';
import '../widgets/qibla_sky.dart';
import 'azkar_screen.dart' show words;
import 'qibla_rooms.dart';
import 'setup_screen.dart' show chooseCity;

export '../services/qibla.dart' show bearingDelta;

const _gold = Color(0xffffd589);
const _muted = Color(0xffc1d1e9);
const _navy = Color(0xff0a1932);

enum _LocationIssue { disabled, denied, unavailable }

class QiblaScreen extends StatefulWidget {
  // Saved prayer location, used only as a fallback if GPS is unavailable.
  final Coordinates? place;
  final String? city;
  const QiblaScreen({super.key, this.place, this.city});
  @override
  State<QiblaScreen> createState() => _Qibla();
}

class _Qibla extends State<QiblaScreen> with WidgetsBindingObserver {
  static const _channel = EventChannel('baraka30/compass');
  late Coordinates? _place = widget.place;
  late String? _city = widget.city;
  late QiblaTarget? _target = _place == null ? null : QiblaTarget(_place!);
  double? _gpsError;
  _LocationIssue? _issue;
  int _locationRequest = 0;
  bool _locating = true;
  bool _foreground = true;
  bool _active = false;
  bool _buzzed = false;
  bool _mat = false, _viewingRooms = false;
  late final SteadyHeading _steady = SteadyHeading(() {
    if (!mounted) return;
    if (_steady.heading != null && _reading.aligned(_target!.bearing)) {
      HapticFeedback.mediumImpact();
    }
    setState(() {});
  });
  StreamSubscription<dynamic>? _subscription;
  CompassReading _reading = const CompassReading(CompassStatus.preview);

  String t(String en, String am) => words(context, en, am);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_locate());
  }

  @override
  void dispose() {
    _steady.reset();
    WidgetsBinding.instance.removeObserver(this);
    _subscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (!_active) return;
    if (_foreground) {
      _start();
    } else {
      _stop(CompassStatus.starting, true);
    }
  }

  void _stop([
    CompassStatus status = CompassStatus.preview,
    bool resume = false,
  ]) {
    _subscription?.cancel();
    _subscription = null;
    _steady.reset();
    setState(() {
      _active = resume;
      _buzzed = false;
      _reading = CompassReading(status);
    });
  }

  void _start() {
    final place = _place;
    final target = _target;
    if (_subscription != null ||
        _locating ||
        place == null ||
        target == null ||
        target.needsLocalGuidance(city: _city, accuracyMeters: _gpsError)) {
      return;
    }
    if (!_foreground || _viewingRooms) {
      _stop(CompassStatus.starting, true);
      return;
    }
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      _stop(CompassStatus.unavailable);
      return;
    }
    setState(() {
      _active = true;
      _issue = null;
      _reading = const CompassReading(CompassStatus.starting);
    });
    _subscription = _channel
        .receiveBroadcastStream([place.latitude, place.longitude])
        .timeout(const Duration(seconds: 6))
        .listen(
          (event) {
            final reading = CompassReading.fromEvent(event);
            if (reading.status == CompassStatus.unavailable) {
              _stop(CompassStatus.unavailable);
              return;
            }
            if (_mat) {
              _steady.add(reading);
            } else if (reading.aligned(target.bearing) && !_buzzed) {
              _buzzed = true;
              HapticFeedback.selectionClick();
            } else if (reading.heading != null &&
                bearingDelta(target.bearing, reading.heading!).abs() > 10) {
              _buzzed = false;
            }
            setState(() => _reading = reading);
          },
          onError: (Object error) {
            _stop(
              error is PlatformException && error.code == 'denied'
                  ? CompassStatus.denied
                  : CompassStatus.unavailable,
            );
          },
          onDone: () => _stop(CompassStatus.unavailable),
        );
  }

  // Location overrides last only for this screen and never reschedule prayers.
  Future<void> _changeLocation() async {
    if (_locating) return _pickCity();
    final gps = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              t('Location for this compass', 'ለዚህ ኮምፓስ የሚሆን ቦታ'),
              style: Theme.of(ctx).textTheme.titleMedium,
            ),
            ListTile(
              leading: const Icon(Icons.my_location),
              title: Text(t('Use my location', 'ያለሁበትን ቦታ ተጠቀም')),
              onTap: () => Navigator.pop(ctx, true),
            ),
            ListTile(
              leading: const Icon(Icons.location_city),
              title: Text(t('Choose a city', 'ከተማ ይምረጡ')),
              onTap: () => Navigator.pop(ctx, false),
            ),
          ],
        ),
      ),
    );
    if (!mounted || gps == null) return;
    if (!gps) return _pickCity();
    _stop();
    setState(() {
      _locating = true;
      _issue = null;
    });
    await _locate();
  }

  Future<void> _pickCity() async {
    final city = await chooseCity(context);
    if (city == null || !mounted) return;
    final (lat, lon) = places[city]!;
    _usePlace(Coordinates(lat, lon), city: city);
  }

  Future<void> _locate() async {
    final request = ++_locationRequest;
    bool current() => mounted && request == _locationRequest;
    void fail(_LocationIssue issue) {
      if (!current()) return;
      setState(() {
        _locating = false;
        _issue = issue;
        _gpsError = null;
      });
    }

    late final Position pos;
    try {
      if (!await locationServicesEnabled()) {
        fail(_LocationIssue.disabled);
        return;
      }
      if (!current()) return;
      var permission = await Geolocator.checkPermission();
      if (!current()) return;
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (!current()) return;
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        fail(_LocationIssue.denied);
        return;
      }
      pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
    } catch (_) {
      fail(_LocationIssue.unavailable);
      return;
    }
    if (!current()) return;
    _usePlace(Coordinates(pos.latitude, pos.longitude), accuracy: pos.accuracy);
  }

  void _usePlace(Coordinates place, {String? city, double? accuracy}) {
    // A late GPS response must never replace a manual selection.
    _locationRequest++;
    final live = _active || _locating;
    _stop();
    setState(() {
      _locating = false;
      _issue = null;
      _place = place;
      _target = QiblaTarget(place);
      _city = city;
      _gpsError = accuracy;
    });
    if (live) _start();
  }

  void _toggleMat() {
    _steady.reset();
    setState(() {
      _mat = !_mat;
      _buzzed = false;
    });
    if (_mat && !_active && !_locating) _start();
  }

  Future<void> _rooms({bool save = false}) async {
    final heading = _steady.heading;
    if (_viewingRooms || (save && (heading == null || !_active))) return;
    final turn = save ? bearingDelta(_target!.bearing, heading!) : null;
    final resume = _active;
    _viewingRooms = true;
    if (_active) _stop();
    final openMat = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => QiblaRooms(newTurn: turn)),
    );
    if (!mounted) return;
    _viewingRooms = false;
    if (openMat == true) setState(() => _mat = true);
    if (resume || _active || openMat == true) _start();
  }

  Future<void> _camera() async {
    final place = _place;
    final target = _target;
    if (place == null || target == null) return;
    try {
      await const MethodChannel(
        'baraka30/reader',
      ).invokeMethod<void>('qiblaCamera', {
        'lat': place.latitude,
        'lon': place.longitude,
        'bearing': target.bearing,
        'am': t('en', 'am') == 'am',
      });
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t('Camera unavailable', 'ካሜራ አይገኝም'))),
        );
      }
    }
  }

  void _help() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                t('Finding the Qibla', 'ቂብላን ማግኘት'),
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Text(
                t(
                  'The compass starts with your current location. Tap the location to refresh GPS or choose a city for this session. City locations use the city center.',
                  'ኮምፓሱ አሁን ባሉበት ቦታ ይጀምራል። GPS ለማደስ ወይም ለዚህ ጊዜ ብቻ ከተማ ለመምረጥ ቦታውን ይንኩ። የከተማው መሃል ግምት ነው።',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                t(
                  'The preview keeps north at the top. The bearing is the angle clockwise from true north to the Kaaba. You can use it with a separate true-north compass.',
                  'ቅድመ እይታው ሰሜንን ወደ ላይ ያሳያል። አንግሉ ከእውነተኛ ሰሜን በሰዓት አቅጣጫ ወደ ካዕባ ይለካል።',
                ),
              ),
              const SizedBox(height: 12),
              Text(
                t(
                  'Start the compass, hold your phone flat and turn until the gold arrow points to the top of the screen. Move away from metal and magnets if the reading drifts.',
                  'ኮምፓሱን አስጀምረው ስልኩን በጠፍጣፋ ይያዙ። ወርቃማው ቀስት ወደ ላይ እስኪያመለክት ይዙሩ። ከብረትና ከማግኔት ይራቁ።',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  (String, String) _guidance(bool nearby) {
    if (_locating) {
      return (
        t('Finding your location…', 'ቦታዎን በመፈለግ ላይ…'),
        t('Live guidance starts when GPS is ready.', 'GPS ሲዘጋጅ ኮምፓሱ ይጀምራል።'),
      );
    }
    if (nearby) {
      return (
        t('Near the Kaaba', 'ከካዕባ አጠገብ'),
        t(
          'Follow local mosque guidance. A small location error can change the direction.',
          'የአካባቢውን መስጊድ አቅጣጫ ይከተሉ። ትንሽ የቦታ ስህተት አቅጣጫውን ሊቀይር ይችላል።',
        ),
      );
    }
    switch (_reading.status) {
      case CompassStatus.preview:
        final issue = _issue;
        if (issue != null) {
          return (
            switch (issue) {
              _LocationIssue.disabled => t(
                'Location is off',
                'የቦታ አገልግሎት ጠፍቷል',
              ),
              _LocationIssue.denied => t(
                'Location access denied',
                'የቦታ ፈቃድ አልተሰጠም',
              ),
              _LocationIssue.unavailable => t('GPS unavailable', 'GPS አይገኝም'),
            },
            _target == null
                ? t(
                    'Choose a city or retry GPS from the location menu.',
                    'ከተማ ይምረጡ ወይም GPS እንደገና ይሞክሩ።',
                  )
                : t(
                    'North-up preview. Check this location before starting.',
                    'ሰሜን ወደ ላይ። ከመጀመርዎ በፊት ቦታውን ያረጋግጡ።',
                  ),
          );
        }
        return (
          t('North-up preview', 'ሰሜን ወደ ላይ'),
          t(
            'Check your location, then start the compass.',
            'ቦታዎን ያረጋግጡና ኮምፓሱን ያስጀምሩ።',
          ),
        );
      case CompassStatus.starting:
        return (
          t('Finding north…', 'ሰሜንን በመፈለግ ላይ…'),
          t('Hold your phone flat, screen up.', 'ስልኩን በጠፍጣፋ ይያዙ።'),
        );
      case CompassStatus.tilted:
        return (
          t('Hold your phone flat', 'ስልኩን በጠፍጣፋ ይያዙ'),
          t('Keep the screen facing up to resume.', 'ለመቀጠል ማያ ገጹን ወደ ላይ ያድርጉ።'),
        );
      case CompassStatus.calibrate:
        return (
          t('Low accuracy', 'ዝቅተኛ ትክክለኛነት'),
          t(
            'Move away from metal and move your phone in a figure eight.',
            'ከብረት ይራቁ። ስልኩን በስምንት ቅርጽ ያንቀሳቅሱ።',
          ),
        );
      case CompassStatus.denied:
        return (
          t('Location access needed', 'የቦታ ፈቃድ ያስፈልጋል'),
          t(
            'Allow location in Settings for live true north.',
            'ለእውነተኛ ሰሜን የቦታ ፈቃድ ይስጡ።',
          ),
        );
      case CompassStatus.unavailable:
        return (
          t('Compass unavailable', 'ኮምፓስ አይገኝም'),
          t(
            'Use the bearing below with a true-north compass.',
            'ከታች ያለውን አንግል በእውነተኛ ሰሜን ኮምፓስ ይጠቀሙ።',
          ),
        );
      case CompassStatus.tracking:
        final bearing = _target!.bearing;
        final turn = bearingDelta(bearing, _reading.heading!);
        final error = _reading.accuracy;
        final subtitle = error == null
            ? t('Heading accuracy unknown', 'የአቅጣጫ ትክክለኛነት አይታወቅም')
            : '${t("Heading accuracy", "የአቅጣጫ ትክክለኛነት")} ±${error.ceil()}°';
        if (_reading.aligned(bearing)) {
          return (t('Facing the Qibla', 'ወደ ቂብላ አቅጣጫ ነዎት'), subtitle);
        }
        if (turn.abs() < 5) {
          return (t('Check calibration', 'ኮምፓሱን ያረጋግጡ'), subtitle);
        }
        final label = turn > 0
            ? t('Turn right', 'ወደ ቀኝ ይዙሩ')
            : t('Turn left', 'ወደ ግራ ይዙሩ');
        return ('$label ${turn.abs().round()}°', subtitle);
    }
  }

  @override
  Widget build(BuildContext context) {
    final target = _locating ? null : _target;
    final distance = target?.distanceKm;
    final nearby =
        target?.needsLocalGuidance(city: _city, accuracyMeters: _gpsError) ??
        false;
    final facing =
        target != null && !nearby && _reading.aligned(target.bearing);
    final aligned = facing && (!_mat || _steady.heading != null);
    final (title, hint) = _mat && facing
        ? (
            aligned
                ? t('Mat aligned', 'ምንጣፉ ተስተካክሏል')
                : t('Hold steady', 'ሳያንቀሳቅሱ ይያዙ'),
            t(
              'Keep the phone parallel to the long edge of your mat.',
              'ስልኩን ከምንጣፉ ረጅም ጠርዝ ጋር ትይዩ ያድርጉ።',
            ),
          )
        : _guidance(nearby);
    final showArrow = !nearby && (!_active || _reading.heading != null);
    final location = target == null
        ? t('Location options', 'የቦታ አማራጮች')
        : _city ??
              (_gpsError == null
                  ? t('Last GPS location', 'የመጨረሻ GPS ቦታ')
                  : '${t("Current location", "ያሉበት ቦታ")} · ±${_gpsError!.ceil()} ${t("m", "ሜ")}');
    final screen = MediaQuery.sizeOf(context);
    final diameter = math.min(
      screen.width - 24,
      (screen.height * .45).clamp(248.0, 412.0),
    );
    final km = distance == null
        ? null
        : NumberFormat(distance < 10 ? '0.0' : '#,##0', 'en').format(distance);
    return Scaffold(
      backgroundColor: _navy,
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: SingleChildScrollView(
          child: Column(
            children: [
              Stack(
                children: [
                  const Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(painter: QiblaSky()),
                    ),
                  ),
                  SafeArea(
                    bottom: false,
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const SizedBox(width: 6),
                            const BackButton(color: Colors.white),
                            Expanded(
                              child: Text(
                                _mat
                                    ? t('Prayer mat', 'የሶላት ምንጣፍ')
                                    : t('Qibla compass', 'የቂብላ ኮምፓስ'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: t('How to use', 'አጠቃቀም'),
                              onPressed: _help,
                              icon: const Icon(
                                Icons.info_outline_rounded,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 22),
                          child: TextButton(
                            style: TextButton.styleFrom(
                              foregroundColor: _gold,
                              backgroundColor: const Color(0x16ffffff),
                              side: const BorderSide(color: Color(0x30ffffff)),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 9,
                              ),
                            ),
                            onPressed: _changeLocation,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 20,
                                  color: _gold,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    _locating
                                        ? t('Locating…', 'በመፈለግ ላይ…')
                                        : location,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.expand_more,
                                  size: 20,
                                  color: _muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          width: diameter,
                          child: _mat
                              ? PrayerMat(
                                  turn: target != null && showArrow
                                      ? bearingDelta(
                                          target.bearing,
                                          _reading.heading ?? 0,
                                        )
                                      : null,
                                  aligned: aligned,
                                )
                              : QiblaDial(
                                  bearing: showArrow ? target?.bearing : null,
                                  heading: _reading.heading,
                                  aligned: aligned,
                                ),
                        ),
                        const SizedBox(height: 36),
                      ],
                    ),
                  ),
                ],
              ),
              SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 470),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(22, 14, 22, 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            title,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 25,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                              color: aligned
                                  ? const Color(0xff77f6c4)
                                  : Colors.white,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _mat && !facing && _reading.heading != null
                                ? '${t("Turn the phone and mat together.", "ስልኩንና ምንጣፉን አብረው ያዙሩ።")} $hint'
                                : hint,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: _muted,
                              fontSize: 15,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 19),
                          Wrap(
                            alignment: WrapAlignment.spaceEvenly,
                            children: [
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: _gold,
                                ),
                                onPressed: _toggleMat,
                                icon: Icon(
                                  _mat
                                      ? Icons.explore_outlined
                                      : Icons.rotate_90_degrees_ccw_outlined,
                                ),
                                label: Text(
                                  _mat
                                      ? t('Compass', 'ኮምፓስ')
                                      : t('Prayer mat', 'የሶላት ምንጣፍ'),
                                ),
                              ),
                              TextButton.icon(
                                style: TextButton.styleFrom(
                                  foregroundColor: _gold,
                                ),
                                onPressed: () => _rooms(),
                                icon: const Icon(Icons.meeting_room_outlined),
                                label: Text(t('My rooms', 'ክፍሎቼ')),
                              ),
                              if (target != null &&
                                  !nearby &&
                                  !kIsWeb &&
                                  defaultTargetPlatform ==
                                      TargetPlatform.android)
                                TextButton.icon(
                                  style: TextButton.styleFrom(
                                    foregroundColor: _gold,
                                  ),
                                  onPressed: _camera,
                                  icon: const Icon(Icons.camera_alt_outlined),
                                  label: Text(t('AR camera', 'ካሜራ')),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (_mat && _active)
                            _roomPanel()
                          else
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: const Color(0xff13294a),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: const Color(0xff2a4262),
                                ),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: _metric(
                                        t('True bearing', 'ከእውነተኛ ሰሜን'),
                                        nearby ? '—' : target?.degrees ?? '—',
                                      ),
                                    ),
                                    Container(
                                      width: 1,
                                      height: 40,
                                      color: const Color(0xff385070),
                                    ),
                                    Expanded(
                                      child: _metric(
                                        t('To the Kaaba', 'ወደ ካዕባ'),
                                        km == null
                                            ? '—'
                                            : '$km ${t("km", "ኪሜ")}',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: _active
                                  ? const Color(0xff243e62)
                                  : _gold,
                              foregroundColor: _active ? Colors.white : _navy,
                              minimumSize: const Size(48, 56),
                              textStyle: const TextStyle(
                                fontFamily: 'Roboto',
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            onPressed: target == null
                                ? _pickCity
                                : nearby
                                ? _changeLocation
                                : _active
                                ? () => _stop()
                                : _start,
                            icon: Icon(
                              target == null || nearby
                                  ? Icons.location_on_outlined
                                  : _active
                                  ? Icons.stop_circle_outlined
                                  : Icons.explore_outlined,
                            ),
                            label: Text(
                              target == null
                                  ? t('Choose a city', 'ከተማ ይምረጡ')
                                  : nearby
                                  ? t('Change location', 'ቦታ ቀይር')
                                  : _active
                                  ? t('Stop compass', 'ኮምፓስ አቁም')
                                  : t('Start live compass', 'ኮምፓስ አስጀምር'),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _roomPanel() {
    final ready = _steady.heading != null;
    final acceptable = (_reading.accuracy ?? 100) <= 10;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xff13294a),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xff385070)),
      ),
      child: Column(
        children: [
          Text(
            t('Remember this room', 'ይህን ክፍል ያስቀምጡ'),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            t(
              'From your prayer spot, point the top of your phone at a fixed landmark, like a door. Hold still to save the angle.',
              'ከሶላት ቦታዎ የስልኩን ጫፍ እንደ በር ወዳለ ቋሚ ምልክት ያዙ። አንግሉን ለማስቀመጥ ሳያንቀሳቅሱ ይያዙ።',
            ),
            textAlign: TextAlign.center,
            style: const TextStyle(color: _muted, height: 1.35, fontSize: 15),
          ),
          const SizedBox(height: 12),
          TweenAnimationBuilder<double>(
            key: ValueKey((_steady.sequence, _steady.collecting)),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : SteadyHeading.hold,
            tween: Tween(
              begin: 0,
              end: ready
                  ? 1
                  : _steady.collecting &&
                        !MediaQuery.disableAnimationsOf(context)
                  ? .96
                  : 0,
            ),
            builder: (_, v, _) => LinearProgressIndicator(
              value: ready ? 1 : v,
              backgroundColor: _navy,
              color: ready ? const Color(0xff77f6c4) : _gold,
            ),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: ready ? () => _rooms(save: true) : null,
            icon: Icon(
              ready ? Icons.bookmark_add_outlined : Icons.center_focus_strong,
            ),
            label: Text(
              ready
                  ? t('Save this angle', 'አንግሉን አስቀምጥ')
                  : acceptable
                  ? t('Hold steady', 'ሳያንቀሳቅሱ ይያዙ')
                  : t('Waiting for accuracy', 'ትክክለኛ ንባብ ይጠብቁ'),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: _gold,
              foregroundColor: _navy,
              disabledForegroundColor: _muted,
              disabledBackgroundColor: const Color(0xff243e62),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, String value) => Column(
    children: [
      Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(color: _muted, fontSize: 14),
      ),
      const SizedBox(height: 4),
      Text(
        value,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 23,
          color: _gold,
          fontWeight: FontWeight.w700,
        ),
      ),
    ],
  );
}
