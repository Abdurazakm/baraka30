import 'dart:async';

import 'package:baraka30/screens/home_screen.dart';
import 'package:baraka30/screens/prayer_screen.dart';
import 'package:baraka30/screens/setup_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/services/prayer_location.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Phone extends GeolocatorPlatform {
  bool enabled = true;
  bool supported = true;
  int checks = 0, prompts = 0, fixes = 0;
  LocationPermission permission = LocationPermission.whileInUse;
  LocationPermission answer = LocationPermission.whileInUse;
  Completer<Position>? waiting;
  double lat = 9.03, lng = 38.74;

  @override
  Future<bool> isLocationServiceEnabled() {
    checks++;
    if (!supported) throw UnsupportedError('Location unavailable');
    return Future.value(enabled);
  }

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async {
    prompts++;
    return permission = answer;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    fixes++;
    return waiting?.future ?? Future.value(position);
  }

  Position get position => Position(
    latitude: lat,
    longitude: lng,
    timestamp: DateTime.now(),
    accuracy: 500,
    altitude: 0,
    altitudeAccuracy: 0,
    heading: 0,
    headingAccuracy: 0,
    speed: 0,
    speedAccuracy: 0,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Phone phone;
  late SharedPreferences prefs;
  late PrayerLocation location;
  setUp(() async {
    final original = GeolocatorPlatform.instance;
    phone = _Phone();
    GeolocatorPlatform.instance = phone;
    addTearDown(() => GeolocatorPlatform.instance = original);
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    location = PrayerLocation.of(prefs);
  });

  test(
    'A platform without location support leaves the controls usable',
    () async {
      phone.supported = false;
      expect(await location.refresh(), isFalse);
      expect(location.status, LocationStatus.unable);
      expect(selectedPlace(prefs), isNull);
      await location.selectCity('Riyadh');
      expect(selectedPlace(prefs)!.latitude, cities['Riyadh']!.$1);
    },
  );

  test(
    'A tap during an automatic check asks once and shares the fix',
    () async {
      phone.permission = LocationPermission.denied;
      final automatic = location.refresh();
      expect(location.status, LocationStatus.idle);
      final tapped = location.refresh(explicit: true);
      expect(location.status, LocationStatus.checking);
      expect(await automatic, isTrue);
      expect(await tapped, isTrue);
      expect(phone.prompts, 1);
      expect(phone.fixes, 1);
      expect(location.status, LocationStatus.ready);
    },
  );

  Future<void> show(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      AppLanguageScope(
        controller: AppLanguageController(),
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  test(
    'Automatic refresh uses permission but never prompts or invents a city',
    () async {
      phone.permission = LocationPermission.denied;
      expect(await location.refresh(), isFalse);
      expect(phone.prompts, 0);
      expect(selectedPlace(prefs), isNull);
      phone.answer = LocationPermission.deniedForever;
      expect(await location.refresh(explicit: true), isFalse);
      expect(await location.refresh(explicit: true), isFalse);
      expect(phone.prompts, 1);
      expect(phone.fixes, 0);
      expect(location.status, LocationStatus.deniedForever);
    },
  );

  test(
    'Offline, unavailable and invalid fixes preserve the saved position',
    () async {
      expect(await location.refresh(), isTrue);
      final timestamp = prefs.getInt(PrayerLocation.updatedKey);
      final version = locationChanges.value;
      phone.enabled = false;
      expect(await location.refresh(), isFalse);
      expect(location.status, LocationStatus.serviceOff);
      phone.enabled = true;
      phone.lat = double.nan;
      expect(await location.refresh(), isFalse);
      phone.waiting = Completer<Position>();
      final lookup = location.refresh();
      await Future<void>.delayed(Duration.zero);
      phone.waiting!.completeError(TimeoutException('No fix'));
      expect(await lookup, isFalse);
      expect(location.status, LocationStatus.unable);
      expect(selectedPlace(prefs)!.latitude, 9.03);
      expect(prefs.getInt(PrayerLocation.updatedKey), timestamp);
      expect(locationChanges.value, version);
    },
  );

  test(
    'A city wins over a pending fix and a failed switch back to GPS',
    () async {
      phone.waiting = Completer<Position>();
      final first = location.refresh();
      final second = location.refresh();
      await Future<void>.delayed(Duration.zero);
      expect(phone.fixes, 1);
      await location.selectCity('Riyadh');
      phone.waiting!.complete(phone.position);
      expect(await first, isFalse);
      expect(await second, isFalse);
      expect(prefs.containsKey('user_lat'), isFalse);
      phone.enabled = false;
      expect(await location.refresh(explicit: true), isFalse);
      expect(prefs.getString('prayer.city'), 'Riyadh');
      expect(selectedPlace(prefs)!.latitude, cities['Riyadh']!.$1);
    },
  );

  testWidgets('Setup proposes device location and asks only on confirmation', (
    tester,
  ) async {
    phone.permission = LocationPermission.denied;
    await prefs.setStringList('prayer.alerts', []);
    var done = false;
    await show(
      tester,
      SetupScreen(prefs: prefs, onFinished: () => done = true),
    );
    expect(find.text('Current location'), findsOneWidget);
    expect(phone.checks, 0);
    await tester.scrollUntilVisible(find.text('Get started'), 160);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(done, isTrue);
    expect(phone.prompts, 1);
    expect(selectedPlace(prefs)!.longitude, phone.lng);
    expect(prefs.containsKey('prayer.city'), isFalse);
  });

  testWidgets('Home follows the device on resume, then respects a saved city', (
    tester,
  ) async {
    await prefs.setString(
      'daily_ayah_date',
      DateTime.now().toIso8601String().split('T').first,
    );
    await show(tester, const HomeScreen());
    expect(find.text('Current location'), findsOneWidget);
    expect(phone.fixes, 1);
    phone.lat = 21.39;
    phone.lng = 39.86;
    Future<void> resume() async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
    }

    await resume();
    expect(selectedPlace(prefs)!.latitude, phone.lat);
    await tester.tap(find.text('Current location'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Riyadh'));
    await tester.pumpAndSettle();
    final checks = phone.checks;
    await resume();
    expect(phone.checks, checks);
    expect(prefs.getString('prayer.city'), 'Riyadh');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Prayer respects a previous city until the user switches back', (
    tester,
  ) async {
    await prefs.setString('prayer.city', 'Riyadh');
    await show(tester, const PrayerScreen());
    expect(phone.checks, 0);
    await tester.tap(find.text('Riyadh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use my location'));
    await tester.pumpAndSettle();
    expect(prefs.containsKey('prayer.city'), isFalse);
    expect(find.text('Current location'), findsOneWidget);
    expect(selectedPlace(prefs)!.longitude, phone.lng);
    await tester.pumpWidget(const SizedBox());
  });
}
