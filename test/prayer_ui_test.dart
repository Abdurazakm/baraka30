import 'dart:io';
import 'dart:ui' as ui;
import 'package:adhan/adhan.dart';
import 'package:baraka30/appearance.dart';
import 'package:baraka30/screens/prayer_screen.dart';
import 'package:baraka30/services/app_language.dart';
import 'package:baraka30/widgets/solar_path.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('Sun marker measures elapsed daylight and hides after sunset', () {
    final start = DateTime.utc(2026, 12, 15, 3);
    final end = start.add(const Duration(hours: 12));
    final day = Daylight(start, end);
    expect(day.fraction(start.subtract(const Duration(seconds: 1))), isNull);
    expect(day.fraction(start), 0);
    expect(day.fraction(start.add(const Duration(hours: 6))), .5);
    expect(day.fraction(end), isNull);
  });
  test('Preset adjustments remain in the schedule only', () {
    final date = DateTime.utc(2026, 12, 15);
    final city = Coordinates(24.71, 46.68);
    final regular = calculate(city, date, false)!;
    for (final method in methods.keys) {
      final times = calculate(city, date, false, method: method)!;
      final sun = Daylight.from(times, method)!;
      expect(sun.sunrise, regular.sunrise);
      expect(sun.sunset, regular.maghrib);
      if (method == CalculationMethod.dubai) {
        expect(times.maghrib.difference(sun.sunset).inMinutes, 3);
      }
    }
  });

  const fonts = String.fromEnvironment('PREVIEW_FONTS');
  final key = GlobalKey();
  late AppLanguageController controller;

  Future<void> show(
    WidgetTester tester, {
    int hour = 11,
    double width = 412,
    double scale = 1,
    bool dark = false,
    bool located = true,
  }) async {
    SharedPreferences.setMockInitialValues({
      if (located) 'prayer.city': 'Riyadh',
      if (scale > 1) 'prayer.ethiopian': true,
    });
    controller = AppLanguageController();
    tester.view.physicalSize = Size(width, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: AppLanguageScope(
          controller: controller,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: barakaTheme(dark: dark),
            home: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(scale),
                  disableAnimations: scale > 1,
                ),
                child: PrayerScreen(
                  now: () => DateTime.utc(2026, 12, 15, hour, 12),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Future<void> capture(WidgetTester tester, String name) async {
    if (fonts.isEmpty) return;
    final box = key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    await tester.runAsync(() async {
      final picture = await box.toImage(pixelRatio: 2);
      final data = await picture.toByteData(format: ui.ImageByteFormat.png);
      await File(
        'build/prayer-$name.png',
      ).writeAsBytes(data!.buffer.asUint8List());
      picture.dispose();
    });
  }

  testWidgets('Local daylight switches to dated preview and back', (
    tester,
  ) async {
    if (fonts.isNotEmpty) {
      await tester.runAsync(() async {
        for (final font in {
          'Roboto': [
            'roboto-regular.ttf',
            'roboto-medium.ttf',
            'roboto-bold.ttf',
          ],
          'MaterialIcons': ['materialicons-regular.otf'],
        }.entries) {
          final loader = FontLoader(font.key);
          for (final file in font.value) {
            loader.addFont(
              File(
                '$fonts/$file',
              ).readAsBytes().then((b) => ByteData.sublistView(b)),
            );
          }
          await loader.load();
        }
      });
    }
    await show(tester);
    SolarPath arc() => tester.widget<SolarPath>(find.byType(SolarPath));
    await tester.pump(const Duration(milliseconds: 320));
    expect(arc().fraction, inExclusiveRange(.5, 1));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    await capture(tester, 'day');
    expect(find.text('Now'), findsOneWidget);
    await tester.tap(find.byTooltip('Next day'));
    await tester.pumpAndSettle();
    expect(arc().fraction, isNull);
    expect(arc().night, isFalse);
    expect(find.text('Now'), findsNothing);
    await tester.tap(find.text('Back to today'));
    await tester.pumpAndSettle();
    expect(arc().fraction, isNotNull);
    await tester.tap(find.text('Riyadh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Addis Ababa'));
    await tester.pumpAndSettle();
    expect(find.text('Addis Ababa'), findsOneWidget);
  });

  testWidgets('Night sky shows tomorrow after Isha without a sun', (
    tester,
  ) async {
    await show(tester, hour: 18, dark: true);
    await tester.pumpAndSettle();
    final arc = tester.widget<SolarPath>(find.byType(SolarPath));
    expect(arc.night, isTrue);
    expect(arc.fraction, isNull);
    expect(find.textContaining('Tomorrow'), findsOneWidget);
    await capture(tester, 'night');
  });
  testWidgets('Large type and secondary clock on compact display', (
    tester,
  ) async {
    await show(tester, width: 320, scale: 2);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.drag(find.byType(ListView), const Offset(0, -1100));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('No invented position before choosing a city', (tester) async {
    await show(tester, located: false);
    await tester.pumpAndSettle();
    expect(tester.widget<SolarPath>(find.byType(SolarPath)).fraction, isNull);
    expect(find.text('Select city'), findsOneWidget);
    await tester.tap(find.text('Select city'));
    await tester.pumpAndSettle();
    expect(find.text('Search cities'), findsOneWidget);
  });
}
