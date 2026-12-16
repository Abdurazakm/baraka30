import 'dart:async';

import 'package:adhan/adhan.dart';
import 'package:baraka30/appearance.dart';
import 'package:baraka30/screens/qibla_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/qibla.dart';
import 'package:baraka30/services/qibla_room.dart';
import 'package:baraka30/widgets/prayer_mat.dart';
import 'package:baraka30/widgets/qibla_dial.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Gps extends GeolocatorPlatform {
  bool enabled = false;
  LocationPermission permission = LocationPermission.whileInUse;
  int requests = 0;
  // Create the fix inside the widget test's fake clock, on first access.
  late final fix = Completer<Position>();

  @override
  Future<bool> isLocationServiceEnabled() async => enabled;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    requests++;
    return permission;
  }

  @override
  Future<Position> getCurrentPosition({LocationSettings? locationSettings}) =>
      fix.future;

  void locate() => fix.complete(
    Position(
      latitude: 9.03,
      longitude: 38.74,
      timestamp: DateTime.now(),
      accuracy: 6,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    ),
  );
}

void main() {
  test('Great-circle bearings and distances over both hemispheres', () {
    // Independent reference: project the Kaaba unit vector onto the local
    // east and north axes, then take atan2(east, north).
    for (final (lat, lon, bearing, km) in [
      (24.71, 46.68, 243.8412, 790.56),
      (9.03, 38.74, 4.7001, 1382.88),
      (51.5074, -.1278, 118.9872, 4793.78),
      (40.7128, -74.006, 58.4817, 10306.32),
      (-33.8688, 151.2093, 277.4996, 13236.28),
      (35.6762, 139.6503, 292.9987, 9471.86),
    ]) {
      final target = QiblaTarget(Coordinates(lat, lon));
      expect(target.bearing, closeTo(bearing, .001));
      expect(target.distanceKm, closeTo(km, .01));
    }
    expect(QiblaTarget(Qibla.MAKKAH).tooClose, isTrue);
  });

  test('Alignment requires a trustworthy reading and a short turn', () {
    for (final event in [
      [359.0, true, true, 3.0],
      [359.0, true, false, 3.0],
      [359.0, false, true, 3.0],
      [359.0, true, true, 16.0],
      [359.0, true, true, null],
      [double.nan, true, true, 3.0],
      [358.0, true, true, 3.0],
      [],
    ]) {
      expect(
        CompassReading.fromEvent(event).aligned(3),
        event.length == 4 &&
            event[0] == 359 &&
            event[1] == true &&
            event[2] == true &&
            event[3] == 3,
        reason: '$event',
      );
    }
    expect(bearingDelta(3, 359), 4);
    expect(bearingDelta(359, 3), -4);
  });

  const channel = EventChannel('baraka30/compass');
  late MockStreamHandlerEventSink events;
  late _Gps gps;
  Object? sensorLocation;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    final previous = GeolocatorPlatform.instance;
    gps = _Gps();
    GeolocatorPlatform.instance = gps;
    addTearDown(() => GeolocatorPlatform.instance = previous);
  });
  int starts = 0;
  int stops = 0;
  Future<void> open(
    WidgetTester tester, {
    String? city = 'Riyadh',
    double scale = 1,
  }) async {
    starts = stops = 0;
    sensorLocation = null;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockStreamHandler(
      channel,
      MockStreamHandler.inline(
        onListen: (args, sink) {
          starts++;
          events = sink;
          sensorLocation = args;
        },
        onCancel: (_) => stops++,
      ),
    );
    addTearDown(() => messenger.setMockStreamHandler(channel, null));
    await tester.pumpWidget(
      AppLanguageScope(
        controller: AppLanguageController(),
        child: MaterialApp(
          theme: barakaTheme(),
          home: MediaQuery(
            data: MediaQueryData.fromView(
              tester.view,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: QiblaScreen(
              place: city == null
                  ? null
                  : city == 'Riyadh'
                  ? Coordinates(24.71, 46.68)
                  : Coordinates(21.39, 39.86),
              city: city,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> press(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'GPS replaces the saved city and starts live guidance immediately',
    (tester) async {
      gps.enabled = true;
      await open(tester);
      expect(find.text('Finding your location…'), findsOneWidget);
      expect(find.text('243.8°'), findsNothing);
      expect(starts, 0);
      gps.locate();
      await tester.pumpAndSettle();
      expect(sensorLocation, [9.03, 38.74]);
      expect(starts, 1);
      expect(find.text('Current location · ±6 m'), findsOneWidget);
      expect(find.byType(QiblaDial), findsOneWidget);
      expect(find.text('Globe & map'), findsNothing);
      expect(find.text('Satellite'), findsNothing);
      expect(find.text('4.7°'), findsOneWidget);
      events.success([5.0, true, true, 3.0]);
      await tester.pumpAndSettle();
      expect(find.text('Facing the Qibla'), findsOneWidget);
      await press(tester, 'Current location · ±6 m');
      await press(tester, 'Choose a city');
      await press(tester, 'Riyadh');
      expect(sensorLocation, [24.71, 46.68]);
      expect(starts, 2);
      expect(find.text('Facing the Qibla'), findsNothing);
      await press(tester, 'Riyadh');
      await press(tester, 'Use my location');
      expect(starts, 3);
      expect(sensorLocation, [9.03, 38.74]);
      await press(tester, 'Stop compass');
    },
  );

  testWidgets('A manual city wins over a delayed first GPS fix', (
    tester,
  ) async {
    gps.enabled = true;
    await open(tester, city: null);
    await press(tester, 'Choose a city');
    await press(tester, 'Riyadh');
    gps.locate();
    await tester.pumpAndSettle();
    expect(starts, 1);
    expect(sensorLocation, [24.71, 46.68]);
    expect(find.text('Riyadh'), findsOneWidget);
    await press(tester, 'Stop compass');
  });

  testWidgets(
    'Permission denied with no saved location leaves a usable picker',
    (tester) async {
      gps.enabled = true;
      gps.permission = LocationPermission.denied;
      await open(tester, city: null);
      expect(gps.requests, 1);
      expect(starts, 0);
      expect(find.text('Location access denied'), findsOneWidget);
      expect(tester.widget<QiblaDial>(find.byType(QiblaDial)).bearing, isNull);
      await press(tester, 'Choose a city');
      await press(tester, 'Riyadh');
      expect(find.text('243.8°'), findsOneWidget);
      await press(tester, 'Start live compass');
      expect(sensorLocation, [24.71, 46.68]);
      await press(tester, 'Stop compass');
    },
  );

  testWidgets('Preview, live turns, low confidence and stale readings', (
    tester,
  ) async {
    await open(tester);
    QiblaDial dial() => tester.widget<QiblaDial>(find.byType(QiblaDial));
    expect(find.text('243.8°'), findsOneWidget);
    expect(find.text('791 km'), findsOneWidget);
    expect(find.text('Location is off'), findsOneWidget);
    expect(starts, 0);
    expect(dial().heading, isNull);
    await press(tester, 'Start live compass');
    expect(starts, 1);
    expect(dial().bearing, isNull);
    events.success([210.0, true, true, 4.0]);
    await tester.pumpAndSettle();
    expect(find.text('Turn right 34°'), findsOneWidget);
    events.success([275.0, true, true, 4.0]);
    await tester.pumpAndSettle();
    expect(find.text('Turn left 31°'), findsOneWidget);
    events.success([244.0, true, true, 4.0]);
    await tester.pumpAndSettle();
    expect(dial().aligned, isTrue);
    events.success([244.0, false, true, 4.0]);
    await tester.pumpAndSettle();
    expect(dial().bearing, isNull);
    expect(find.text('Hold your phone flat'), findsOneWidget);
    events.success([244.0, true, true, 25.0]);
    await tester.pumpAndSettle();
    expect(dial().aligned, isFalse);
    expect(find.text('Low accuracy'), findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(find.text('Compass unavailable'), findsOneWidget);
    expect(stops, 1);
    expect(dial().heading, isNull);
    await press(tester, 'Start live compass');
    expect(starts, 2);
    events.error(code: 'unavailable');
    await tester.pumpAndSettle();
    expect(stops, 2);
    expect(find.text('Compass unavailable'), findsOneWidget);
  });

  testWidgets(
    'Live tracking stops in background and restarts without stale alignment',
    (tester) async {
      await open(tester);
      await press(tester, 'Start live compass');
      events.success([244.0, true, true, 4.0]);
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pumpAndSettle();
      expect(stops, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(starts, 2);
      expect(find.text('Facing the Qibla'), findsNothing);
      await press(tester, 'Stop compass');
      expect(stops, 2);
    },
  );

  testWidgets('Small display and large text, local city switch', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await open(tester, scale: 2);
    await press(tester, 'Riyadh');
    await press(tester, 'Choose a city');
    await press(tester, 'Addis Ababa');
    expect(find.text('4.7°'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('No city-center needle in Makkah', (tester) async {
    await open(tester, city: 'Makkah');
    expect(find.text('Near the Kaaba'), findsOneWidget);
    expect(find.text('Start live compass'), findsNothing);
    expect(tester.widget<QiblaDial>(find.byType(QiblaDial)).bearing, isNull);
  });

  testWidgets(
    'Steady heading handles north, jitter, stale data and uncertainty',
    (tester) async {
      final steady = SteadyHeading(() {});
      addTearDown(steady.reset);
      void feed(double angle, [double? error = 4]) =>
          steady.add(CompassReading(CompassStatus.tracking, angle, error));
      feed(359);
      await tester.pump(const Duration(milliseconds: 750));
      feed(1);
      await tester.pump(const Duration(milliseconds: 500));
      feed(0);
      await tester.pump(const Duration(milliseconds: 250));
      expect(steady.heading, 0);
      feed(4);
      expect(steady.heading, isNull);
      feed(4, 11);
      expect(steady.collecting, isFalse);
      feed(4, null);
      expect(steady.collecting, isFalse);
      feed(4);
      await tester.pump(const Duration(milliseconds: 1300));
      expect(steady.collecting, isFalse);
      expect(steady.heading, isNull);
    },
  );

  testWidgets(
    'Prayer mat needs a stable signal and clears immediately on tilt',
    (tester) async {
      await open(tester);
      await press(tester, 'Prayer mat');
      expect(starts, 1);
      PrayerMat mat() => tester.widget<PrayerMat>(find.byType(PrayerMat));
      for (var i = 0; i < 5; i++) {
        events.success([244.0, true, true, 3.0]);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        if (i == 0) expect(mat().aligned, isFalse);
      }
      expect(mat().aligned, isTrue);
      expect(find.text('Mat aligned'), findsOneWidget);
      expect(find.text('Save this angle'), findsOneWidget);
      events.success([244.0, false, true, 3.0]);
      await tester.pumpAndSettle();
      expect(mat().turn, isNull);
      expect(find.text('Save this angle'), findsNothing);
      await press(tester, 'Compass');
      expect(find.byType(QiblaDial), findsOneWidget);
      await press(tester, 'Stop compass');
    },
  );

  testWidgets(
    'Room guide works without a GPS fix, supports deletion and stores only labels and turn',
    (tester) async {
      await QiblaRoom.write([const QiblaRoom('Bedroom', 'Door', -37.3)]);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList(QiblaRoom.key), ['["Bedroom","Door",-37.3]']);
      await open(tester, city: null);
      await press(tester, 'My rooms');
      await press(tester, 'Bedroom');
      expect(find.text('37° to the left'), findsOneWidget);
      expect(starts, 0);
      await tester.drag(find.byType(ListView).first, const Offset(0, -480));
      await tester.pumpAndSettle();
      await press(tester, 'Delete guide');
      await press(tester, 'Delete');
      expect(await QiblaRoom.load(), isEmpty);
      await press(tester, 'Open prayer mat');
      expect(find.byType(PrayerMat), findsOneWidget);
      expect(starts, 0);
    },
  );
}
